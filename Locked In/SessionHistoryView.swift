import SwiftUI

struct SessionHistoryView: View {
    @Binding var sessions: [SavedSession]
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            List {
                ForEach(sessions) { session in
                    SessionHistoryRow(session: session)
                }
                .onDelete(perform: deleteSessions)
            }
            .navigationTitle("History")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if !sessions.isEmpty {
                        EditButton()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func deleteSessions(at offsets: IndexSet) {
        sessions.remove(atOffsets: offsets)
        // Persist the change
        if let encoded = try? JSONEncoder().encode(sessions) {
            UserDefaults.standard.set(encoded, forKey: "SavedSessions")
        }
    }
}

struct SessionHistoryRow: View {
    let session: SavedSession
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(formattedDate(session.startDate))
                .font(.headline)
            
            HStack {
                Label {
                    Text(formatDuration(session.flowDuration))
                } icon: {
                    Image(systemName: "clock")
                        .foregroundStyle(Color(.systemIndigo))
                }
                
                Spacer()
                
                Label {
                    Text(formatDuration(session.distractionDuration))
                } icon: {
                    Image(systemName: "bell.slash")
                        .foregroundStyle(.secondary)
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
    
    private func formattedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute]
        formatter.unitsStyle = .abbreviated
        return formatter.string(from: duration) ?? "0m"
    }
} 