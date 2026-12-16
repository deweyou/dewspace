import Foundation
import Testing

@testable import LauncherCore

@Test func searchRanksAndMatchesLocalizedNames() {
  let apps = ["Intercom", "Terminal", "Ter", "Google Chrome"].map {
    Application(url: URL(filePath: "/\($0).app"), name: $0 == "Terminal" ? "终端" : $0)
  }
  #expect(Application.search(" TER ", in: apps).map(\.name) == ["Ter", "终端", "Intercom"])
  #expect(Application.search("终", in: apps).first?.name == "终端")
  #expect(Application.search("googlech", in: apps).first?.name == "Google Chrome")
  #expect(Application.search("  ", in: apps).isEmpty)
  #expect(Application.search("xyz", in: apps).isEmpty)
}

@Test func systemUtilitiesAreIndexedOnce() {
  let system = URL(filePath: "/System/Applications")
  let apps = Application.scan([system, system])
  #expect(apps.filter { $0.url.lastPathComponent == "Terminal.app" }.count == 1)
  #expect(apps.allSatisfy { $0.url.pathExtension == "app" && !$0.url.path.contains(".app/") })
}

@Test func pinyinAndFuzzySearch() {
  let apps = [
    Application(url: URL(filePath: "/Terminal.app"), name: "终端"),
    Application(url: URL(filePath: "/Calculator.app"), name: "计算器"),
    Application(url: URL(filePath: "/Music.app"), name: "音乐"),
    Application(url: URL(filePath: "/Visual Studio Code.app"), name: "Visual Studio Code"),
    Application(url: URL(filePath: "/ZoomDisplay.app"), name: "ZoomDisplay"),
  ]
  for query in ["zhongduan", "zhongd", "zduan", "zhōng duān", "trm", "ZHD"] {
    #expect(Application.search(query, in: apps).first?.name == "终端")
  }
  #expect(Application.search("zd", in: apps).count == 2)
  #expect(Application.search("jsuanq", in: apps).first?.name == "计算器")
  #expect(Application.search("jsq", in: apps).first?.name == "计算器")
  #expect(Application.search("yinyue", in: apps).first?.name == "音乐")
  #expect(Application.search("vsc", in: apps).first?.name == "Visual Studio Code")
  #expect(Application.search("mrt", in: apps).isEmpty)
}

@Test func exactAndPrefixBeforeLooseMatches() {
  let apps = ["Terminal", "Trm", "TrmTool", "UltraTrm"].map {
    Application(url: URL(filePath: "/\($0).app"), name: $0)
  }
  #expect(
    Application.search("trm", in: apps).map(\.name) == ["Trm", "TrmTool", "UltraTrm", "Terminal"])
}
@Test func singleLettersOnlyMatchWordStarts() {
  let apps = ["Google Chrome", "Calculator", "Music", "Visual Studio Code"].map {
    Application(url: URL(filePath: "/\($0).app"), name: $0)
  }
  #expect(
    Application.search("c", in: apps).map(\.name) == [
      "Calculator", "Google Chrome", "Visual Studio Code",
    ])
}
