/*
 Copyright 2025 Adobe. All rights reserved.
 This file is licensed to you under the Apache License, Version 2.0 (the "License");
 you may not use this file except in compliance with the License. You may obtain a copy
 of the License at http://www.apache.org/licenses/LICENSE-2.0

 Unless required by applicable law or agreed to in writing, software distributed under
 the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR REPRESENTATIONS
 OF ANY KIND, either express or implied. See the License for the specific language
 governing permissions and limitations under the License.
 */

import Foundation
import SwiftUI

struct ComposerDisclaimer: View {
    @Environment(\.conciergeTheme) private var theme

    var onLinkTap: ((URL) -> Void)?

    private var alignment: (text: TextAlignment, frame: Alignment) {
        Self.resolvedAlignment(theme.layout.disclaimerTextAlign)
    }

    var body: some View {
        Text(attributedDisclaimerText)
            .font(.system(size: theme.components.disclaimer.fontSize, weight: theme.components.disclaimer.fontWeight.toSwiftUIFontWeight()))
            .multilineTextAlignment(alignment.text)
            .frame(maxWidth: .infinity, alignment: alignment.frame)
            .fixedSize(horizontal: false, vertical: true)
            .environment(\.openURL, OpenURLAction { url in
                onLinkTap?(url)
                return .systemAction
            })
    }

    static func resolvedAlignment(_ alignment: ConciergeTextAlignment?) -> (text: TextAlignment, frame: Alignment) {
        switch alignment ?? .center {
        case .leading:
            return (.leading, .leading)
        case .center:
            return (.center, .center)
        case .trailing:
            return (.trailing, .trailing)
        }
    }

    private var attributedDisclaimerText: AttributedString {
        LinkedTextFormatter.format(
            text: theme.disclaimer.text,
            links: theme.disclaimer.links,
            textColor: theme.components.disclaimer.textColor.color,
            linkColor: theme.colors.primary.text.color
        )
    }
}
