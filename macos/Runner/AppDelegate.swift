import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  override func applicationDidFinishLaunching(_ notification: Notification) {
    super.applicationDidFinishLaunching(notification)
    MenuLocalization.apply(to: NSApp.mainMenu)
  }
}

/// 主菜单（MainMenu.xib）里的文字写死成英文，系统语言是中文时按这里的对照表换成中文，
/// 并把 APP_NAME 换成程序名。系统自己加的菜单项（听写、表情与符号等）和文件选择窗口
/// 由 Info.plist 的 CFBundleLocalizations 决定语言，不在这里处理。
enum MenuLocalization {
  static func apply(to menu: NSMenu?) {
    guard let menu = menu else { return }
    let table = currentTable()
    let appName =
      Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
      ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String
      ?? ProcessInfo.processInfo.processName
    localize(menu, table: table, appName: appName)
    // 主窗口的标题也是 APP_NAME（标题栏隐藏了，但「窗口」菜单的窗口列表会显示它）
    for window in NSApp.windows where window.title.contains("APP_NAME") {
      window.title = window.title.replacingOccurrences(of: "APP_NAME", with: appName)
    }
  }

  private static func localize(_ menu: NSMenu, table: [String: String]?, appName: String) {
    menu.title = translate(menu.title, table: table, appName: appName)
    for item in menu.items {
      item.title = translate(item.title, table: table, appName: appName)
      if let sub = item.submenu { localize(sub, table: table, appName: appName) }
    }
  }

  private static func translate(_ title: String, table: [String: String]?, appName: String) -> String {
    let text = table?[title] ?? title
    return text.replacingOccurrences(of: "APP_NAME", with: appName)
  }

  /// 和系统窗口用同一种语言：取系统按首选语言列表和 CFBundleLocalizations 选出的本地化
  /// （首选语言里第一个程序支持的，例如「日语、简体中文」会选简体中文），英文时保持原样
  private static func currentTable() -> [String: String]? {
    guard let lang = Bundle.main.preferredLocalizations.first?.lowercased(), lang.hasPrefix("zh") else { return nil }
    return lang.hasPrefix("zh-hant") ? hantTable : hansTable
  }

  private static let hansTable: [String: String] = [
    "About APP_NAME": "关于 APP_NAME",
    "Preferences…": "设置…",
    "Services": "服务",
    "Hide APP_NAME": "隐藏 APP_NAME",
    "Hide Others": "隐藏其他",
    "Show All": "全部显示",
    "Quit APP_NAME": "退出 APP_NAME",
    "Edit": "编辑",
    "Undo": "撤销",
    "Redo": "重做",
    "Cut": "剪切",
    "Copy": "拷贝",
    "Paste": "粘贴",
    "Paste and Match Style": "粘贴并匹配样式",
    "Delete": "删除",
    "Select All": "全选",
    "Find": "查找",
    "Find…": "查找…",
    "Find and Replace…": "查找并替换…",
    "Find Next": "查找下一个",
    "Find Previous": "查找上一个",
    "Use Selection for Find": "使用所选内容查找",
    "Jump to Selection": "跳到所选内容",
    "Spelling and Grammar": "拼写和语法",
    "Show Spelling and Grammar": "显示拼写和语法",
    "Check Document Now": "立即检查文稿",
    "Check Spelling While Typing": "键入时检查拼写",
    "Check Grammar With Spelling": "检查拼写和语法",
    "Correct Spelling Automatically": "自动纠正拼写",
    "Substitutions": "替换",
    "Show Substitutions": "显示替换",
    "Smart Copy/Paste": "智能拷贝/粘贴",
    "Smart Quotes": "智能引号",
    "Smart Dashes": "智能破折号",
    "Smart Links": "智能链接",
    "Data Detectors": "数据检测器",
    "Text Replacement": "文本替换",
    "Transformations": "转换",
    "Make Upper Case": "转为大写",
    "Make Lower Case": "转为小写",
    "Capitalize": "首字母大写",
    "Speech": "语音",
    "Start Speaking": "开始朗读",
    "Stop Speaking": "停止朗读",
    "Spelling": "拼写",
    "View": "显示",
    "Enter Full Screen": "进入全屏幕",
    "Window": "窗口",
    "Minimize": "最小化",
    "Zoom": "缩放",
    "Bring All to Front": "前置全部窗口",
    "Help": "帮助",
  ]

  private static let hantTable: [String: String] = [
    "About APP_NAME": "關於 APP_NAME",
    "Preferences…": "設定…",
    "Services": "服務",
    "Hide APP_NAME": "隱藏 APP_NAME",
    "Hide Others": "隱藏其他",
    "Show All": "顯示全部",
    "Quit APP_NAME": "結束 APP_NAME",
    "Edit": "編輯",
    "Undo": "還原",
    "Redo": "重做",
    "Cut": "剪下",
    "Copy": "拷貝",
    "Paste": "貼上",
    "Paste and Match Style": "貼上並符合樣式",
    "Delete": "刪除",
    "Select All": "全選",
    "Find": "尋找",
    "Find…": "尋找…",
    "Find and Replace…": "尋找與取代…",
    "Find Next": "尋找下一個",
    "Find Previous": "尋找上一個",
    "Use Selection for Find": "使用所選範圍尋找",
    "Jump to Selection": "跳至所選範圍",
    "Spelling and Grammar": "拼字與文法",
    "Show Spelling and Grammar": "顯示拼字與文法",
    "Check Document Now": "立即檢查文件",
    "Check Spelling While Typing": "輸入時檢查拼字",
    "Check Grammar With Spelling": "檢查拼字與文法",
    "Correct Spelling Automatically": "自動修正拼字",
    "Substitutions": "替代",
    "Show Substitutions": "顯示替代",
    "Smart Copy/Paste": "智慧型拷貝/貼上",
    "Smart Quotes": "智慧型引號",
    "Smart Dashes": "智慧型破折號",
    "Smart Links": "智慧型連結",
    "Data Detectors": "資料偵測器",
    "Text Replacement": "文字替代",
    "Transformations": "變換",
    "Make Upper Case": "轉為大寫",
    "Make Lower Case": "轉為小寫",
    "Capitalize": "首字大寫",
    "Speech": "語音",
    "Start Speaking": "開始朗讀",
    "Stop Speaking": "停止朗讀",
    "Spelling": "拼字",
    "View": "顯示方式",
    "Enter Full Screen": "進入全螢幕",
    "Window": "視窗",
    "Minimize": "縮到最小",
    "Zoom": "縮放",
    "Bring All to Front": "將此程式所有視窗移至最前",
    "Help": "輔助說明",
  ]
}
