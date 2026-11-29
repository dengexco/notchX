//
//  LottieAnimationContainer.swift
//  boringNotch
//
//  Created by Richard Kunkli on 2024. 10. 29..
//

import SwiftUI
import Defaults

struct LottieAnimationContainer: View {
    @Default(.selectedVisualizer) var selectedVisualizer
    var body: some View {
        // No remote default: a third-party animation is only fetched when the user adds one.
        if let selectedVisualizer {
            LottieView(url: selectedVisualizer.url, speed: selectedVisualizer.speed, loopMode: .loop)
        } else {
            AudioSpectrumView(isPlaying: .constant(true))
        }
    }
}

#Preview {
    LottieAnimationContainer()
}
