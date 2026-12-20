import SwiftUI

struct ContentView: View {
    var body: some View {
        VStack(spacing: 8) {
            Text("Moneta")
                .font(.largeTitle.bold())
                .accessibilityIdentifier("title")
            Text("Personal finance, mock data only")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding()
    }
}

#Preview {
    ContentView()
}
