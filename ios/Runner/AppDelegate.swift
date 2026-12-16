import Flutter
import UIKit
import UserNotifications
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let notificationHandler = NotificationHandler()
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let center = UNUserNotificationCenter.current()
    center.delegate = notificationHandler
    let actions = ["Да", "Нет"].map { UNNotificationAction(identifier: $0, title: $0, options: []) }
    center.setNotificationCategories([UNNotificationCategory(identifier: "block", actions: actions, intentIdentifiers: [], options: [])])
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LifePetSystem") else { return }
    FlutterMethodChannel(name: "lifepet/system", binaryMessenger: registrar.messenger()).setMethodCallHandler { [weak self] call, result in
      self?.handle(call,result)
    }
  }

  private var lastSchedule = ""
  private let center = UNUserNotificationCenter.current()
  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "installedAt": result(nil)
    case "ack":
      let done = Set(call.arguments as? [String] ?? [])
      notificationHandler.answers = notificationHandler.answers.filter { !done.contains($0) }
      result(nil)
    case "notify":
      center.getNotificationSettings { settings in
        if settings.authorizationStatus == .denied {
          DispatchQueue.main.async { UIApplication.shared.open(URL(string:UIApplication.openSettingsURLString)!) }
        } else {
          self.center.requestAuthorization(options:[.alert,.sound]) { _,_ in }
        }
      }
      result(nil)
    case "sync":
      guard let args = call.arguments as? [String:Any] else { result(nil); return }
      let today = args["plan"] as? String ?? "[]"
      let daily = args["daily"] as? String ?? today
      let temp = args["temporaryDay"] as? String ?? ""
      let questions = args["alerts"] as? Bool ?? false
      let name = args["petName"] as? String ?? "LifePet"
      let done = Set(args["done"] as? [String] ?? [])
      let plan = decode(today)
      let wants = questions || plan.contains { priority($0) > 0 }
      if let shared = UserDefaults(suiteName:"group.com.example.petlife") {
        let avatar = args["avatar"] as? String ?? ""
        let label = args["name"] as? String ?? name
        let mood = args["status"] as? String ?? ""
        let pink = args["pink"] as? Bool ?? false
        let stamp = (args["stamp"] as? NSNumber)?.doubleValue ?? 0
        if shared.string(forKey:"avatar") != avatar || shared.string(forKey:"name") != label ||
            shared.string(forKey:"status") != mood || shared.bool(forKey:"pink") != pink ||
            stamp - shared.double(forKey:"stamp") > 900000 {
          shared.set(avatar,forKey:"avatar")
          shared.set(label,forKey:"name")
          shared.set(mood,forKey:"status")
          shared.set(pink,forKey:"pink")
          shared.set(stamp,forKey:"stamp")
          if #available(iOS 14.0, *) { WidgetCenter.shared.reloadTimelines(ofKind:"Companion") }
        }
        if shared.string(forKey:"plan") != today || shared.string(forKey:"daily") != daily || shared.string(forKey:"temp") != temp {
          shared.set(today,forKey:"plan")
          shared.set(daily,forKey:"daily")
          shared.set(temp,forKey:"temp")
          if #available(iOS 14.0, *) { WidgetCenter.shared.reloadTimelines(ofKind:"DayClock") }
        }
      }
      center.getNotificationSettings { settings in
        DispatchQueue.main.async {
          if wants && settings.authorizationStatus == .notDetermined {
            self.center.requestAuthorization(options:[.alert,.sound]) { _,_ in }
          }
          let allowed = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
          let signature = [today,daily,temp,name,String(questions),String(allowed),self.day(Date()),done.sorted().joined(separator:",")].joined(separator:";")
          if signature != self.lastSchedule {
            self.lastSchedule = signature
            self.center.removeAllPendingNotificationRequests()
            self.center.removeDeliveredNotifications(withIdentifiers:Array(done))
            if allowed && wants { self.schedule(plan,self.decode(daily),temp,questions,name,done) }
          }
          result(["allowed":allowed,"access":false,"sleep":[0,0],"answers":self.notificationHandler.answers] as [String:Any])
        }
      }
    default: result(FlutterMethodNotImplemented)
    }
  }

  private func decode(_ raw:String) -> [[Any]] {
    (try? JSONSerialization.jsonObject(with:Data(raw.utf8))) as? [[Any]] ?? []
  }
  private func priority(_ b:[Any]) -> Int { b.count > 7 ? (b[7] as? Int ?? 0) : 0 }
  private func day(_ d:Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier:"en_US_POSIX")
    f.dateFormat = "dd.MM.yyyy"
    return f.string(from:d)
  }

  private func schedule(_ today:[[Any]], _ daily:[[Any]], _ temp:String, _ questions:Bool, _ name:String, _ done:Set<String>) {
    let calendar = Calendar.current
    let now = Date()
    var count = 0
    func add(_ content:UNMutableNotificationContent,_ date:Date,_ key:String) {
      guard count < 60 else { return }
      count += 1
      content.sound = .default
      let parts = calendar.dateComponents([.year,.month,.day,.hour,.minute],from:date)
      let trigger = UNCalendarNotificationTrigger(dateMatching:parts,repeats:false)
      center.add(UNNotificationRequest(identifier:key,content:content,trigger:trigger),withCompletionHandler:nil)
    }
    for offset in 0...60 {
      guard count < 60, let start = calendar.date(byAdding:.day,value:offset,to:calendar.startOfDay(for:now)) else { break }
      let blocks = day(start) == temp ? today : daily
      for (i,b) in blocks.enumerated() {
        guard let minute = b[0] as? Int, let date = calendar.date(bySettingHour:minute/60,minute:minute%60,second:0,of:start), date > now else { continue }
        let end = blocks[(i+1)%blocks.count][0] as? Int ?? 0
        if priority(b)>0 {
          let c = UNMutableNotificationContent()
          c.title = priority(b)==2 ? name+" звонит · тестовый вызов" : "LifePet · Начало блока"
          c.body = (b[1] as? String ?? "") + String(format:" · %02d:%02d – %02d:%02d",minute/60,minute%60,end/60,end%60)
          add(c,date,"start-"+day(date)+"-"+String(minute))
        }
        if !questions { continue }
        let previous = date.addingTimeInterval(-1)
        let source = day(previous) == temp ? today : daily
        guard !source.isEmpty else { continue }
        let block = source[(i+source.count-1)%source.count]
        let id = (block.count>5 ? block[5] : block[0]) as? Int ?? 0
        let key = day(previous)+"|"+String(id)
        if done.contains(key) { continue }
        let c = UNMutableNotificationContent()
        c.title = "LifePet · "+(block[1] as? String ?? "")
        let title = block[1] as? String ?? ""
        switch block[2] as? Int ?? -1 {
        case 0: c.body = "Удалось выспаться?"
        case 2: c.body = "Ты был на занятии «"+title+"»?"
        case 3: c.body = "Добрался до места?"
        case 5: c.body = "Удалось отдохнуть?"
        default: c.body = "Удалось выполнить «"+title+"»?"
        }
        c.categoryIdentifier = "block"
        let question:[Any] = [day(previous),block,minute==0 ? 1440 : minute]
        if let data = try? JSONSerialization.data(withJSONObject:question) {
          c.userInfo = ["question":String(decoding:data,as:UTF8.self)]
        }
        add(c,date,key)
      }
    }
  }

}

private final class NotificationHandler: NSObject, UNUserNotificationCenterDelegate {
  private let store = UserDefaults.standard
  var answers: [String] {
    get { store.stringArray(forKey:"answers") ?? [] }
    set { store.set(newValue, forKey:"answers") }
  }

  func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
    completionHandler([.alert,.sound])
  }
  func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
    let request = response.notification.request
    DispatchQueue.main.async { [self] in
    if ["Да","Нет"].contains(response.actionIdentifier), let q = request.content.userInfo["question"] as? String {
      let value = response.actionIdentifier == "Да" ? "1" : "0"
      answers += [q,request.identifier+"|"+value+"|"+String(Int(Date().timeIntervalSince1970*1000))]
    }
    completionHandler()
    }
  }
}
