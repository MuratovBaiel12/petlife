import UIKit
import SwiftUI
import WidgetKit

struct Slot {
    let start: Int
    let title: String
    let color: Color
    init(_ row: [Any]) {
        start = row[0] as? Int ?? 0
        title = row[1] as? String ?? ""
        let colors: [Int] = [0xbca6f9,0xffda70,0x84c8fa,0xffab88,0x8edbb2,0xffaac6,0x7adad5]
        let index = (row.count > 4 ? row[4] as? Int : nil) ?? (row[2] as? Int ?? 6)
        let rgb = colors[min(6,max(0,index))]
        color = Color(red:Double(rgb>>16)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255)
    }
}
struct Entry: TimelineEntry {
    let date: Date
    let slots: [Slot]
}
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(date:Date(),slots:[Slot([0,"Сон",0]),Slot([480,"Утро",1]),Slot([600,"Учёба",2]),Slot([960,"Отдых",5])])
    }
    func getSnapshot(in context: Context, completion: @escaping (Entry)->Void) {
        completion(entry(Date()))
    }
    func entry(_ date: Date) -> Entry {
        let store = UserDefaults(suiteName:"group.com.example.petlife")
        let format = DateFormatter()
        format.locale = Locale(identifier:"en_US_POSIX")
        format.dateFormat = "dd.MM.yyyy"
        let key = store?.string(forKey:"temp") == format.string(from:date) ? "plan" : "daily"
        let raw = store?.string(forKey:key) ?? "[]"
        let rows = (try? JSONSerialization.jsonObject(with:Data(raw.utf8))) as? [[Any]] ?? []
        return Entry(date:date,slots:rows.map(Slot.init))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>)->Void) {
        let now = Date()
        let cal = Calendar.current
        let start = cal.startOfDay(for:now)
        var entries = [entry(now)]
        for offset in 0...1 {
            guard let day = cal.date(byAdding:.day,value:offset,to:start) else {continue}
            let schedule = entry(day)
            if offset == 1 {entries.append(schedule)}
            for slot in schedule.slots where slot.start > 0 {
                if let d = cal.date(bySettingHour:slot.start/60,minute:slot.start%60,second:0,of:day),d > now {
                    entries.append(Entry(date:d,slots:schedule.slots))
                }
            }
        }
        completion(Timeline(entries:entries,policy:.atEnd))
    }
}
struct Dial: View {
    let entry: Entry
    var body: some View {
        let blocks = entry.slots
        let cal = Calendar.current
        let minute = cal.component(.hour,from:entry.date)*60 + cal.component(.minute,from:entry.date)
        let active = blocks.lastIndex(where:{$0.start <= minute}) ?? blocks.count-1
        HStack {
            ZStack {
                ForEach(blocks.indices,id: \.self) { i in
                    let end = blocks[(i+1)%blocks.count].start
                    let length = (end > blocks[i].start ? end : end+1440) - blocks[i].start
                    Circle().trim(from:0,to:CGFloat(length)/1440)
                        .stroke(blocks[i].color,lineWidth:i == active ? 22 : 16)
                        .rotationEffect(.degrees(Double(blocks[i].start)/4-90))
                }
                VStack { Text("00"); Spacer(); HStack {Text("18"); Spacer(); Text("06")}; Spacer(); Text("12") }.font(.caption2.bold()).padding(13)
            }.aspectRatio(1,contentMode:.fit).padding(12)
            if active >= 0 {
                let next = blocks[(active+1)%blocks.count]
                let boundary = cal.nextDate(after:entry.date, matching:DateComponents(hour:next.start/60, minute:next.start%60), matchingPolicy:.nextTime)
                VStack(alignment:.leading,spacing:5) {
                    Text(blocks[active].title).font(.headline)
                    Text("до "+String(format:"%02d:%02d",next.start/60,next.start%60)).bold()
                    if let end = boundary { Text(end, style:.timer).font(.caption).monospacedDigit() }
                    Text(next.title).font(.caption)
                }
            } else { Text("Открой LifePet") }
        }.padding(6).foregroundColor(Color(red:0.22,green:0.17,blue:0.16))
    }
}
struct DayClock: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind:"DayClock",provider:Provider()) { entry in
            if #available(iOS 17.0, *) {
                Dial(entry:entry).containerBackground(for:.widget){ Color(red:1,green:0.98,blue:0.94) }
            } else { Dial(entry:entry).background(Color.white) }
        }.configurationDisplayName("План дня").description("Блоки на 24 часа").supportedFamilies([.systemMedium])
    }
}


struct PetEntry: TimelineEntry {
    let date = Date()
    let name: String
    let status: String
    let picture: Data
    let stamp: Double
    let pink: Bool
}
struct PetProvider: TimelineProvider {
    func placeholder(in context: Context) -> PetEntry {
        PetEntry(name:"Моти",status:"В ритме",picture:Data(),stamp:0,pink:false)
    }
    func getSnapshot(in context: Context, completion: @escaping (PetEntry)->Void) {
        let s = UserDefaults(suiteName:"group.com.example.petlife")
        completion(PetEntry(name:s?.string(forKey:"name") ?? "LifePet",
                            status:s?.string(forKey:"status") ?? "Открой приложение",
                            picture:Data(base64Encoded:s?.string(forKey:"avatar") ?? "") ?? Data(),
                            stamp:s?.double(forKey:"stamp") ?? 0,
                            pink:s?.bool(forKey:"pink") ?? false))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<PetEntry>)->Void) {
        getSnapshot(in:context) { entry in completion(Timeline(entries:[entry],policy:.never)) }
    }
}
struct PetFace: View {
    let value: PetEntry
    var body: some View {
        VStack(spacing:3) {
            if let image = UIImage(data:value.picture) {
                Image(uiImage:image).resizable().interpolation(.none).scaledToFit()
            } else { Text("🐱").font(.title) }
            Text(value.name).font(.headline).lineLimit(1)
            Text(value.status).font(.caption).multilineTextAlignment(.center)
            if value.stamp > 0 {
                Text(Date(timeIntervalSince1970:value.stamp/1000),style:.relative).font(.caption2)
            }
        }.foregroundColor(Color(red:0.22,green:0.17,blue:0.16)).padding(5)
    }
}
struct CompanionWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind:"Companion",provider:PetProvider()) { entry in
            let background = Color(red:1,green:entry.pink ? 0.77:0.98,blue:entry.pink ? 0.85:0.94)
            if #available(iOS 17.0, *) {
                PetFace(value:entry).containerBackground(for:.widget){background}
            } else { PetFace(value:entry).background(background) }
        }.configurationDisplayName("Питомец").description("Твой питомец или друг").supportedFamilies([.systemSmall])
    }
}
@main struct LifePetWidgets: WidgetBundle {
    var body: some Widget {
        DayClock()
        CompanionWidget()
    }
}
