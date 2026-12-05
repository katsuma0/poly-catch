import SwiftUI
import SwiftData
import PolyCatchCore

/// Home screen: a grid of every trophy you've landed.
struct ShelfView: View {
    @Query private var records: [CatchRecord]
    @AppStorage("shelfSort") private var sortRaw = ShelfSort.date.rawValue
    @State private var showingNewCatch = false
    @State private var showingTestTank = false

    private var sort: ShelfSort { ShelfSort(rawValue: sortRaw) ?? .date }
    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 14)]

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background
                if records.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(sort.sorted(records)) { record in
                                NavigationLink(value: record.id) {
                                    TrophyCard(record: record)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding()
                        .padding(.bottom, 90)
                    }
                }
                VStack {
                    Spacer()
                    Button(Copy.logCatchButton) { showingNewCatch = true }
                        .buttonStyle(ChunkyButtonStyle())
                        .padding(.horizontal, 24)
                        .padding(.bottom, 12)
                }
            }
            .navigationTitle(Copy.shelfTitle)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingTestTank = true
                    } label: {
                        Label(Copy.testTank, systemImage: "ladybug")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker(Copy.sortMenu, selection: $sortRaw) {
                            ForEach(ShelfSort.allCases) { option in
                                Text(option.title).tag(option.rawValue)
                            }
                        }
                    } label: {
                        Label(Copy.sortMenu, systemImage: "arrow.up.arrow.down")
                    }
                }
            }
            .navigationDestination(for: UUID.self) { id in
                if let record = records.first(where: { $0.id == id }) {
                    CatchDetailView(record: record)
                }
            }
            .fullScreenCover(isPresented: $showingNewCatch) {
                NewCatchFlowView()
            }
            .sheet(isPresented: $showingTestTank) {
                TestTankView()
            }
        }
        .preferredColorScheme(.dark)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "fish")
                .font(.system(size: 64, weight: .bold))
                .foregroundStyle(Theme.accent)
            Text(Copy.shelfEmptyTitle)
                .font(Theme.title(24))
            Text(Copy.shelfEmptyBody)
                .font(Theme.body())
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 40)
        }
    }
}

struct TrophyCard: View {
    let record: CatchRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.black.opacity(0.25))
                if let data = record.thumbnailData, let image = UIImage(data: data) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                } else if let data = record.photoData, let image = UIImage(data: data) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                } else {
                    Image(systemName: "fish.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(Theme.accent)
                }
            }
            .frame(height: 130)
            .clipped()

            Text(record.species.displayName)
                .font(Theme.body(15))
                .lineLimit(1)
            HStack {
                Text(UnitMath.inchesString(fromMeters: record.lengthMeters))
                Spacer()
                Text(UnitMath.poundsOunces(fromKilograms: record.estimatedWeightKg))
            }
            .font(.system(size: 13, weight: .medium, design: .rounded))
            .foregroundStyle(.secondary)
            Text(record.caughtAt, style: .date)
                .font(.system(size: 12, design: .rounded))
                .foregroundStyle(.tertiary)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.card))
    }
}
