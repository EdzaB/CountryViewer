//
//  CountryDetailsView.swift
//  CountryViewer
//
//  Created by Edgars Baumanis on 03/03/2026.
//

import SwiftUI

struct CountryDetailsView: View {
    @State private var country: Country
    @State private var isLoadingDetails = false
    @State private var errorMessage: String?

    @Environment(CountryViewModel.self) private var viewModel

    init(country: Country) {
        _country = State(initialValue: country)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                flagSection

                Divider()

                basicInfoSection

                if isLoadingDetails {
                    ProgressView("Loading additional details...")
                        .frame(maxWidth: .infinity)
                        .padding()
                }

                if let errorMessage {
                    ErrorBanner(message: errorMessage)
                }

                if country.population != nil {
                    Divider()
                    additionalDetailsSection
                }
            }
            .padding()
        }
        .navigationTitle(country.name.common)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadDetailsIfNeeded()
        }
    }

    private var flagSection: some View {
        VStack(spacing: 12) {
            CachedAsyncImage(url: URL(string: country.flag.png)) { image in
                image
                    .resizable()
                    .scaledToFill()
            } placeholder: {
                ProgressView()
            }
            .frame(maxWidth: .infinity)
            .frame(height: 200)
            .background(Color.gray.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    private var basicInfoSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(country.name.common)
                .font(.largeTitle)
                .fontWeight(.bold)

            if let official = country.name.official {
                Text(official)
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var additionalDetailsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Details")
                .font(.title2)
                .fontWeight(.semibold)

            TabView {
                if let population = country.population {
                    PopulationCard(
                        population: population,
                        formattedValue: populationFormatted(population)
                    )
                    .tag(0)
                }

                if let capital = country.capital, !capital.isEmpty {
                    DetailCard(
                        icon: "building.2.fill",
                        title: "Capital",
                        value: capital.joined(separator: ", "),
                        color: .green
                    )
                    .tag(1)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .frame(height: 250)
            .shadow(color: .black.opacity(0.15), radius: 10, x: 0, y: 4)
        }
    }

    private func populationFormatted(_ population: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: population)) ?? "\(population)"
    }


    private func loadDetailsIfNeeded() async {
        guard !country.hasDetails else { return }

        isLoadingDetails = true
        errorMessage = nil

        do {
            let detailedCountry = try await viewModel.fetchDetails(for: country.id)
            country = detailedCountry
        } catch {
            errorMessage = "Failed to load additional details: \(error.localizedDescription)"
        }

        isLoadingDetails = false
    }
}
// MARK: - Supporting Views

struct PopulationCard: View {
    let population: Int
    let formattedValue: String

    @State private var animationProgress: Double = 0.0
    @State private var hasAnimated = false

    private var hexagonsNeeded: Int {
        let raw = pow(Double(population), 1.0 / 3.0) * 0.8
        return max(30, min(Int(raw), 1100))
    }

    // Each ring n contains n*6 hexagons, figure out how many rings we need
    private var ringCount: Int {
        var total = 0
        var ring = 5
        while total < hexagonsNeeded && ring <= 40 {
            total += ring * 6
            ring += 1
        }
        return ring - 1
    }

    private var lastRingFill: Double {
        var total = 0
        for r in 5...ringCount { total += r * 6 }

        let excess = total - hexagonsNeeded
        let lastSize = ringCount * 6
        if excess >= lastSize { return 1.0 }
        return max(0, 1.0 - Double(excess) / Double(lastSize))
    }

    var body: some View {
        ZStack {
            Color.blue.opacity(0.05)

            GeometryReader { geometry in
                let hexSize: CGFloat = 22
                let hexagons = generateHexagonalGrid(
                    rings: ringCount,
                    hexSize: hexSize,
                    in: geometry.size
                )

                Canvas { context, size in
                    for (index, position) in hexagons.enumerated() {
                        let baseOpacity = opacityForHexagon(at: index)
                        guard baseOpacity > 0.01 else { continue }

                        let delay = Double(index) / Double(max(hexagons.count, 1))
                        let animatedOpacity: Double
                        if animationProgress >= delay {
                            let fade = min((animationProgress - delay) * 10.0, 1.0)
                            animatedOpacity = baseOpacity * fade
                        } else {
                            animatedOpacity = 0.0
                        }
                        guard animatedOpacity > 0.01 else { continue }

                        let ratio = Double(index) / Double(max(hexagons.count, 1))
                        let color = Color.blue.opacity(0.5 + ratio * 0.3)

                        // Draw the hexagon shape
                        var path = Path()
                        let radius = hexSize / 2
                        for i in 0..<6 {
                            let angle = CGFloat(i) * .pi / 3
                            let pt = CGPoint(
                                x: position.x + radius * cos(angle),
                                y: position.y + radius * sin(angle)
                            )
                            i == 0 ? path.move(to: pt) : path.addLine(to: pt)
                        }
                        path.closeSubpath()

                        context.fill(path, with: .color(color.opacity(animatedOpacity)))

                        let iconSize = hexSize * 0.4
                        if let person = context.resolveSymbol(id: "person") {
                            context.draw(person, in: CGRect(
                                x: position.x - iconSize / 2,
                                y: position.y - iconSize / 2,
                                width: iconSize, height: iconSize
                            ))
                        }
                    }
                } symbols: {
                    Image(systemName: "person.fill")
                        .font(.system(size: 8))
                        .foregroundStyle(.white.opacity(0.8))
                        .tag("person")
                }
                .onAppear {
                    guard !hasAnimated else {
                        animationProgress = 1.0
                        return
                    }
                    hasAnimated = true

                    // Animate over 2 seconds at ~60fps
                    let totalFrames = 120
                    var frame = 0
                    Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { timer in
                        frame += 1
                        animationProgress = Double(frame) / Double(totalFrames)
                        if frame >= totalFrames {
                            animationProgress = 1.0
                            timer.invalidate()
                        }
                    }
                }
            }

            // Label overlay
            VStack(spacing: 12) {
                Image(systemName: "person.3.fill")
                    .font(.system(size: 35))
                    .foregroundStyle(.blue.gradient)
                    .shadow(color: .white.opacity(0.9), radius: 3)

                VStack(spacing: 6) {
                    Text("Population")
                        .font(.subheadline)
                        .foregroundStyle(.black.gradient)
                        .shadow(color: .white.opacity(0.9), radius: 2)

                    Text(formattedValue)
                        .foregroundStyle(.black.gradient)
                        .font(.title3)
                        .fontWeight(.bold)
                        .multilineTextAlignment(.center)
                        .shadow(color: .white.opacity(0.9), radius: 2)
                }
            }
            .padding()
            .background(
                Circle()
                    .fill(.white.opacity(0.9))
                    .blur(radius: 20)
                    .frame(width: 120, height: 120)
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // Hex grid spiral using axial coordinates
    // ref: https://www.redblobgames.com/grids/hexagons/#rings-spiral
    private func generateHexagonalGrid(rings: Int, hexSize: CGFloat, in size: CGSize) -> [CGPoint] {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        var positions: [CGPoint] = []

        // Flat-top hex spacing
        let hSpacing = hexSize * 3.0 / 4.0
        let vSpacing = hexSize * sqrt(3.0) / 2.0

        // Axial direction vectors for the 6 sides of each ring
        let dirs = [(1, 0), (0, 1), (-1, 1), (-1, 0), (0, -1), (1, -1)]

        // Skip inner rings 0-4 so the center stays clear for the label
        for ring in 5...rings {
            var q = 0, r = -ring

            for dir in dirs {
                for _ in 0..<ring {
                    let fq = CGFloat(q), fr = CGFloat(r)
                    positions.append(CGPoint(
                        x: center.x + hSpacing * fq,
                        y: center.y + vSpacing * (fr + fq / 2.0)
                    ))
                    q += dir.0
                    r += dir.1
                }
            }
        }

        return positions
    }

    private func opacityForHexagon(at index: Int) -> Double {
        // Walk rings to figure out which ring this hexagon belongs to
        var counted = 0
        var ring = 5
        while counted + (ring * 6) <= index && ring <= ringCount {
            counted += ring * 6
            ring += 1
        }

        // Fade out hexagons at the edge of the outermost ring
        guard ring == ringCount else { return 0.8 }

        let posInRing = index - counted
        let visible = Int(Double(ring * 6) * lastRingFill)
        guard posInRing >= visible else { return 0.8 }

        // Soft fade over the last few hexagons
        let fade = posInRing - visible
        return fade < 3 ? 0.8 * (1.0 - Double(fade) / 3.0) : 0.0
    }
}

struct DetailCard: View {
    let icon: String
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 50))
                .foregroundStyle(color.gradient)

            VStack(spacing: 8) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.black.gradient)

                Text(value)
                    .foregroundStyle(.black.gradient)
                    .font(.title)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(color.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.1), radius: 5, x: 0, y: 2)
        )
    }
}

struct ErrorBanner: View {
    let message: String

    var body: some View {
        HStack {
            Image(systemName: "exclamationmark.triangle")
            Text(message)
                .font(.caption)
        }
        .foregroundStyle(.white)
        .padding()
        .frame(maxWidth: .infinity)
        .background(Color.red)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
