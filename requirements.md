# macOS向け「ほぼ透明なポモドーロタイマー」アプリ（仮称：Transparent Pomodoro）要件定義書

- **アーキテクチャ設計**：全体の構造をMVVM（Model-View-ViewModel）で整理。
- **技術スタック**：macOSネイティブ開発を優先し、SwiftUIをメインに。
- **詳細機能仕様**：必須機能を中心に、UI/UXのワイヤーフレーム風記述、データモデル、フロー図を追加。
- **テスト・品質保証**：個人の利用環境に合わせて安定性を確保。

このドキュメントを基に、プロトタイプを作成し、GitHubでの公開・個人利用を目的とします。

## 1. 技術スタック

| カテゴリ          | 選択技術/ツール                          | 理由/詳細                                                                 |
|-------------------|-----------------------------------------|---------------------------------------------------------------------------|
| **プログラミング言語** | Swift 5.9+                             | macOSネイティブアプリの標準。型安全でパフォーマンスが高い。              |
| **UIフレームワーク** | SwiftUI (メイン) + AppKit (補助)       | SwiftUIでモダンなUIを素早く構築。AppKitでカスタムウィンドウ（透明・最前面）を扱う（SwiftUIだけでは限界）。 |
| **アーキテクチャ** | MVVM                                   | View（SwiftUI）とロジック（ViewModel）を分離し、テストしやすくする。     |
| **データ管理**    | UserDefaults + Core Data (オプション)  | 設定保存はUserDefaultsでシンプルに。統計機能追加時はCore Dataで永続化。 |
| **通知・サウンド** | UserNotifications + AVFoundation       | システム通知とカスタムサウンド再生。                                     |
| **ショートカット** | 自前実装 (Carbon APIなど)              | グローバルショートカットの実装。 |
| **開発環境**      | Xcode 15+                              | macOSアプリ開発の標準IDE。                                                |
| **対応OS**        | macOS 14.0+ (Deployment Target)        | Sonoma以降をターゲット。                                                  |

- **外部ライブラリ最小限**：パフォーマンスを優先。必須以外は避け、純正APIで実装。
- **なぜSwiftUI？**：宣言的UIで透明度・アニメーションが扱いやすい。AppKit補完でカスタムウィンドウを実現（例: NSWindowでlevel = .floating, isOpaque = false）。

### 2. 詳細アーキテクチャ設計

#### 2.1 データモデル（Model層）

- **PomodoroSession**: セッションの状態を保持。

```swift
  struct PomodoroSession: Codable {
      var workDuration: TimeInterval = 25 * 60  // 秒単位
      var breakDuration: TimeInterval = 5 * 60
      var longBreakDuration: TimeInterval = 15 * 60
      var cyclesBeforeLongBreak: Int = 4
      var currentCycle: Int = 0
      var remainingTime: TimeInterval = 0
      var isWorking: Bool = true
      var isPaused: Bool = true
  }
  ```

- **AppSettings**: カスタム設定。

```swift
  struct AppSettings: Codable {
      var transparency: Double = 0.9  // 0.0〜1.0
      var timerSize: CGFloat = 50.0   // px
      var timerColor: Color = .gray
      var position: CGPoint = .zero   // 画面座標
      var clickThrough: Bool = true
      var soundEnabled: Bool = true
  }
```

- 保存：UserDefaultsでJSONエンコード/デコード。

#### 2.2 ViewModel層

- **TimerViewModel**: タイマーロジックを管理。
  - プロパティ: @Published var session: PomodoroSession, @Published var settings: AppSettings
  - メソッド: startTimer(), pauseTimer(), resetTimer(), updateRemainingTime()（Timer.scheduledTimerで1秒更新）
  - 通知: session.remainingTime == 0 でUserNotifications.trigger()とAVAudioPlayer.play()

#### 2.3 View層（SwiftUI）

- **FloatingTimerView**: メインの透明タイマー。

```swift
  struct FloatingTimerView: View {
      @ObservedObject var viewModel: TimerViewModel
      var body: some View {
          Circle()
              .stroke(viewModel.settings.timerColor, lineWidth: 2)
              .frame(width: viewModel.settings.timerSize)
              .opacity(viewModel.settings.transparency)
              .overlay(Text(formatTime(viewModel.session.remainingTime)).font(.system(size: 12)))
              .position(viewModel.settings.position)
              .gesture(DragGesture().onChanged { /* 位置更新 */ })
              .ignoresSafeArea()  // 最前面表示
      }
  }
```

- **SettingsView**: メニューバーから開く設定パネル（Sheet or Window）。

- **AppDelegate**: AppKitでNSWindowをカスタム（透明・最前面・click-through）。

```swift
  class CustomWindow: NSWindow {
      override init(contentRect: NSRect, styleMask style: NSWindow.StyleMask, backing bufferingType: NSWindow.BackingStoreType, defer flag: Bool) {
          super.init(contentRect: contentRect, styleMask: [.borderless], backing: .buffered, defer: false)
          level = .floating  // 最前面
          isOpaque = false
          backgroundColor = .clear
          ignoresMouseEvents = true  // click-through
      }
  }
```

#### 2.4 アプリ全体フロー

- 起動時: AppDelegateでCustomWindow作成 → SwiftUIのContentViewをホスト → メニューバーアイコン登録（NSStatusBar）。
- ユーザー操作フロー:
  1. アプリ起動 → メニューバーアイコン表示。
  2. アイコンクリック → タイマー表示/非表示トグル。
  3. タイマークリック（click-through OFF時） → 開始/停止。
  4. ショートカット（⌘⌥P） → 開始/停止。
  5. タイマー終了 → 通知 + サウンド + 次のセッション自動開始（オプション）。
- エラー処理: タイマー中断時（アプリ終了など）はUserDefaultsで状態保存、再起動時に復元。

### 3. UI/UX詳細仕様（ワイヤーフレーム風）

- **メインタイマー**: 円形、中心に残り時間テキスト（例: "24:59"）。外周がプログレスバー（作業中: 緑→赤フェード）。
  - サイズ: デフォルト50px、可変20〜100px。
  - 透過: デフォルト90%、マウスオーバーで100%（任意）。
  - 配置: ドラッグ可能、画面端スナップ（例: 右上角に磁石効果）。

- **設定画面**: シンプルなForm。
  - スライダー: 透過率、サイズ。
  - カラーピッカー: 色。
  - トグル: click-through, サウンド。
  - プリセット: 時間設定（25/5, 50/10など）。
  - その他: フルスクリーンメッセージの各種テキスト。

- **通知**: 終了時、マルチディスプレイ対応で全画面にメッセージを一時表示。画面クリックで解除。
