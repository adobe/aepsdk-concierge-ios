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

import SwiftUI
import XCTest
import AEPServices
@testable import AEPBrandConcierge

final class ThemeCSSMapperTests: XCTestCase {
    func test_unknownCSSKeyLogsWhetherItWasKeptOrIgnored() {
        let logging = UnknownCSSKeyLogging()
        let previousLogging = ServiceProvider.shared.loggingService
        let previousFilter = Log.logFilter
        ServiceProvider.shared.loggingService = logging
        Log.logFilter = .debug
        defer {
            ServiceProvider.shared.loggingService = previousLogging
            Log.logFilter = previousFilter
        }
        var theme = ConciergeTheme()
        CSSKeyMapper.apply(cssKey: "--colour-primary", cssValue: "#123456", to: &theme)
        CSSKeyMapper.apply(cssKey: "--app-blank", cssValue: " ", to: &theme)
        CSSKeyMapper.applyNumericValue(cssKey: "--app-width", cssValue: "140", to: &theme)
        CSSKeyMapper.applyNumericValue(cssKey: "--message-border-radius", cssValue: "99", to: &theme)
        XCTAssertEqual(logging.messages, [
            "Unknown CSS key 'colour-primary' kept as a custom variable for app renderers.",
            "Unknown CSS key 'app-blank' ignored.",
            "Unknown CSS key 'app-width' kept as a custom variable for app renderers."
        ], "A misspelled SDK token must stay visible in debug logs; a number for a known token stays silent")
    }

    func test_decodedCSSVariablesUseTheSameValidationAsCSSTokens() throws {
        let values = [
            " --app-color ": "  #abcdef  ",
            "--app-empty": " ",
            "not-css": "value",
            "--color-primary": "#123456",
            "--" + String(repeating: "k", count: 511): "value",
            "--app-long": String(repeating: "v", count: 513),
            "--app-boundary": String(repeating: "v", count: 512)
        ]
        let data = try JSONSerialization.data(withJSONObject: ["cssVariables": values])
        let theme = try JSONDecoder().decode(ConciergeTheme.self, from: data)
        XCTAssertEqual(theme.cssVariables, [
            "--app-color": "#abcdef",
            "--app-boundary": String(repeating: "v", count: 512)
        ])
    }

    func test_decodedCSSVariablesLimitCountAndAllowThemeOverride() throws {
        var values: [String: String] = [:]
        for index in 0..<260 {
            values[String(format: "--app-%03d", index)] = "before"
        }
        let data = try JSONSerialization.data(withJSONObject: [
            "cssVariables": values,
            "theme": ["--app-000": "after", "--app-overflow": "ignored"]
        ])
        let theme = try JSONDecoder().decode(ConciergeTheme.self, from: data)
        XCTAssertEqual(theme.cssVariables.count, 256)
        XCTAssertEqual(theme.cssVariables["--app-000"], "after")
        XCTAssertNil(theme.cssVariables["--app-256"])
        XCTAssertNil(theme.cssVariables["--app-overflow"])
        let roundTrip = try JSONDecoder().decode(ConciergeTheme.self, from: JSONEncoder().encode(theme))
        XCTAssertEqual(roundTrip.cssVariables, theme.cssVariables)
    }

    func test_cssVariablesEncodeWithTheCanonicalKey() throws {
        let json = """
        {"cssVariables":{" --app-accent ":" #000000 ","--app-accent":" #123456 ","--bad":42},
        "theme":{"--message-border-radius":"12px"}}
        """
        let theme = try JSONDecoder().decode(ConciergeTheme.self, from: Data(json.utf8))
        XCTAssertEqual(theme.cssVariables, ["--app-accent": "#123456"])
        XCTAssertEqual(theme.layout.messageBorderRadius, 12)

        let encoded = try JSONEncoder().encode(theme)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        XCTAssertEqual(object["cssVariables"] as? [String: String], theme.cssVariables)
        let roundTrip = try JSONDecoder().decode(ConciergeTheme.self, from: encoded)
        XCTAssertEqual(roundTrip.cssVariables, theme.cssVariables)
        XCTAssertEqual(roundTrip.layout.messageBorderRadius, 12)
    }

    func test_unknownAppTokenIsRetainedAndKnownTokenIsNotDuplicated() throws {
        let json = """
        {"theme":{"--app-accent-color":"  #abcdef  ","--app-spacing":12,
        "--color-primary":"#123456","--app-blank":"  "}}
        """
        let theme = try JSONDecoder().decode(ConciergeTheme.self, from: Data(json.utf8))
        XCTAssertEqual(theme.cssVariables["--app-accent-color"], "#abcdef")
        XCTAssertEqual(theme.cssVariables["--app-spacing"], "12")
        XCTAssertNil(theme.cssVariables["--app-blank"])
        XCTAssertNil(theme.cssVariables["--color-primary"])
        let encoded = try JSONEncoder().encode(theme)
        let roundTrip = try JSONDecoder().decode(ConciergeTheme.self, from: encoded)
        XCTAssertEqual(roundTrip.cssVariables["--app-accent-color"], "#abcdef")
    }

    func test_numericCSSVariablesMatchAndroidValues() throws {
        let json = """
        {"theme":{"--my-card-tile-width":140,"--my-card-disabled-opacity":0.5,
        "--my-card-offset":-140,"--my-card-zero":0,"--my-card-flag":true}}
        """
        let theme = try JSONDecoder().decode(ConciergeTheme.self, from: Data(json.utf8))
        XCTAssertEqual(theme.cssVariables, [
            "--my-card-tile-width": "140",
            "--my-card-disabled-opacity": "0.5",
            "--my-card-offset": "-140",
            "--my-card-zero": "0"
        ])
        let roundTrip = try JSONDecoder().decode(ConciergeTheme.self, from: JSONEncoder().encode(theme))
        XCTAssertEqual(roundTrip.cssVariables, theme.cssVariables)
    }

    func test_numericValueForKnownKeyIsIgnoredAsOnDev() throws {
        let baseline = try JSONDecoder().decode(ConciergeTheme.self, from: Data(#"{"theme":{}}"#.utf8))
        let json = #"{"theme":{"--message-border-radius":99}}"#
        let theme = try JSONDecoder().decode(ConciergeTheme.self, from: Data(json.utf8))
        XCTAssertEqual(theme.layout.messageBorderRadius, baseline.layout.messageBorderRadius)
        XCTAssertTrue(theme.cssVariables.isEmpty)
    }

    func test_malformedCSSVariablesDoNotRejectExistingThemeValues() throws {
        for value in ["42", #""invalid""#, "[]", #"{"--bad":42}"#] {
            let json = #"{"cssVariables":\#(value),"theme":{"--message-border-radius":"12px"}}"#
            let theme = try JSONDecoder().decode(ConciergeTheme.self, from: Data(json.utf8))
            XCTAssertEqual(theme.layout.messageBorderRadius, 12)
            XCTAssertTrue(theme.cssVariables.isEmpty)
        }
    }

    func test_invalidCSSVariableDoesNotDiscardValidSibling() throws {
        let values: [String: Any] = ["--good": "#abcdef", "--bad": 42]
        let data = try JSONSerialization.data(withJSONObject: ["cssVariables": values])
        let theme = try JSONDecoder().decode(ConciergeTheme.self, from: data)
        XCTAssertEqual(theme.cssVariables, ["--good": "#abcdef"])
    }

    func test_emptyCSSVariablesAreOmittedFromEncodedTheme() throws {
        let encoded = try JSONEncoder().encode(ConciergeTheme())
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        XCTAssertNil(object["cssVariables"])
    }

    func test_cssVariables_areBoundedAndOverwritable() {
        var theme = ConciergeTheme()
        CSSKeyMapper.apply(cssKey: "--app-accent", cssValue: "  #123456  ", to: &theme)
        XCTAssertEqual(theme.cssVariables["--app-accent"], "#123456")
        CSSKeyMapper.apply(cssKey: "not-css", cssValue: "value", to: &theme)
        XCTAssertNil(theme.cssVariables["not-css"])
        for index in 0..<260 {
            CSSKeyMapper.apply(cssKey: "--sample-\(index)", cssValue: "value", to: &theme)
        }
        XCTAssertEqual(theme.cssVariables.count, 256)
        CSSKeyMapper.apply(cssKey: "--app-accent", cssValue: "new", to: &theme)
        XCTAssertEqual(theme.cssVariables["--app-accent"], "new")
    }
    
    // MARK: - Key Normalization Tests
    
    func test_apply_withDoubleDashPrefix_normalizesKey() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "--input-height-mobile"
        let cssValue = "52px"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.layout.inputHeight, CGFloat(52))
    }
    
    func test_apply_withoutPrefix_works() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "input-height-mobile"
        let cssValue = "52px"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.layout.inputHeight, CGFloat(52))
    }
    
    // MARK: - Typography Mapping Tests
    
    func test_fontFamily_mapsToTypography() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "font-family"
        let cssValue = "Arial"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.typography.fontFamily, "Arial")
    }
    
    func test_lineHeightBody_mapsToTypography() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "line-height-body"
        let cssValue = "1.75"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.typography.lineHeight, 1.75, accuracy: 0.0001)
    }

    func test_messageFontSize_mapsToTypography() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "message-font-size", cssValue: "18px", to: &theme)

        // Then
        XCTAssertEqual(theme.typography.fontSize, 18, accuracy: 0.0001)
    }

    func test_messageFontWeight_mapsToTypography() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "message-font-weight", cssValue: "600", to: &theme)

        // Then
        XCTAssertEqual(theme.typography.fontWeight, .semibold)
    }

    func test_messageConciergeLinkFontWeight_mapsToTypography() {
        // Given
        var theme = ConciergeTheme()
        XCTAssertNil(theme.typography.linkFontWeight)

        // When
        CSSKeyMapper.apply(cssKey: "message-concierge-link-font-weight", cssValue: "bold", to: &theme)

        // Then
        XCTAssertEqual(theme.typography.linkFontWeight, .bold)
    }

    func test_messageConciergeLinkUnderline_mapsToTypography() {
        // Given
        var theme = ConciergeTheme()
        XCTAssertTrue(theme.typography.linkUnderline)

        // When
        CSSKeyMapper.apply(cssKey: "message-concierge-link-underline", cssValue: "false", to: &theme)

        // Then
        XCTAssertFalse(theme.typography.linkUnderline)
    }

    func test_messageConciergeLinkUnderline_invalidValue_keepsDefault() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "message-concierge-link-underline", cssValue: "notabool", to: &theme)

        // Then
        XCTAssertTrue(theme.typography.linkUnderline)
    }

    // MARK: - Color Mapping Tests

    func test_messageConciergeHeadingColor_isOptionalAndMapsThemeJSON() throws {
        let defaultJSON = ##"{"theme":{"--message-concierge-text":"#123456"}}"##
        let defaultTheme = try JSONDecoder().decode(ConciergeTheme.self, from: Data(defaultJSON.utf8))
        XCTAssertNil(defaultTheme.colors.message.conciergeHeading)

        let configuredJSON = ##"{"theme":{"--message-concierge-heading-color":" #A1B2C380 "}}"##
        let configuredTheme = try JSONDecoder().decode(ConciergeTheme.self, from: Data(configuredJSON.utf8))
        XCTAssertEqual(configuredTheme.colors.message.conciergeHeading?.color.toHexString(), "#A1B2C380")
        XCTAssertNil(configuredTheme.cssVariables["--message-concierge-heading-color"])

        let encoded = try JSONEncoder().encode(configuredTheme)
        let roundTrip = try JSONDecoder().decode(ConciergeTheme.self, from: encoded)
        XCTAssertEqual(roundTrip.colors.message.conciergeHeading?.color.toHexString(), "#A1B2C380")
    }

    func test_messageConciergeHeadingColor_invalidValuesDoNotOverrideExistingColor() {
        for value in ["", " ", "#123", "#GGGGGG", "not-a-color"] {
            var theme = ConciergeTheme()
            CSSKeyMapper.apply(cssKey: "--message-concierge-heading-color", cssValue: value, to: &theme)
            XCTAssertNil(theme.colors.message.conciergeHeading, "Invalid value \(value) must not enable an override")

            CSSKeyMapper.apply(cssKey: "--message-concierge-heading-color", cssValue: "#123456", to: &theme)
            CSSKeyMapper.apply(cssKey: "--message-concierge-heading-color", cssValue: value, to: &theme)
            XCTAssertEqual(theme.colors.message.conciergeHeading?.color.toHexString(), "#123456")
        }
    }

    func test_colorPrimary_mapsToPrimaryColor() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "color-primary"
        let cssValue = "#007BFF"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.colors.primary.primary.color.toHexString(), "#007BFF")
    }
    
    func test_colorText_mapsToPrimaryText() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "color-text"
        let cssValue = "#131313"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.colors.primary.text.color.toHexString(), "#131313")
    }
    
    func test_mainContainerBackground_mapsToSurface() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "main-container-background"
        let cssValue = "#FFFFFF"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.colors.surface.mainContainerBackground.color.toHexString(), "#FFFFFF")
    }
    
    func test_messageUserBackground_mapsToMessageColors() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "message-user-background"
        let cssValue = "#EBEEFF"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.colors.message.userBackground.color.toHexString(), "#EBEEFF")
    }
    
    func test_buttonPrimaryBackground_mapsToButtonColors() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "button-primary-background"
        let cssValue = "#3B63FB"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.colors.button.primaryBackground.color.toHexString(), "#3B63FB")
    }
    
    func test_inputBackground_mapsToInputColors() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "input-background"
        let cssValue = "#FFFFFF"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.colors.input.background.color.toHexString(), "#FFFFFF")
    }
    
    func test_clearIconColor_decodesFromThemeJSON_independentlyOfSendAndMic() throws {
        let json = """
        {"theme":{
            "--input-clear-icon-color":"#FFFFFF",
            "--input-send-icon-color":"#FF0000",
            "--input-mic-icon-color":"#0000FF"
        }}
        """
        let theme = try JSONDecoder().decode(ConciergeTheme.self, from: Data(json.utf8))

        XCTAssertEqual(theme.colors.input.clearIconColor?.color.toHexString(), "#FFFFFF")
        XCTAssertEqual(theme.colors.input.sendIconColor?.color.toHexString(), "#FF0000")
        XCTAssertEqual(theme.colors.input.micIconColor?.color.toHexString(), "#0000FF")
    }

    func test_clearIconColor_omittedOrNull_preservesDefault() throws {
        for json in [
            """
            {"theme":{"--input-send-icon-color":"#FF0000"}}
            """,
            """
            {"theme":{"--input-clear-icon-color":null,"--input-send-icon-color":"#FF0000"}}
            """
        ] {
            let theme = try JSONDecoder().decode(ConciergeTheme.self, from: Data(json.utf8))
            XCTAssertNil(theme.colors.input.clearIconColor)
            XCTAssertEqual(theme.colors.input.sendIconColor?.color.toHexString(), "#FF0000")
        }
    }

    func test_disclaimerColor_mapsToDisclaimer() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "disclaimer-color"
        let cssValue = "#4B4B4B"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.colors.disclaimer.color.toHexString(), "#4B4B4B")
    }
    
    // MARK: - Layout Mapping Tests

    func test_disclaimerTextAlign_mapsToLayout() {
        var theme = ConciergeTheme()

        CSSKeyMapper.apply(cssKey: "--disclaimer-text-align", cssValue: "right", to: &theme)

        XCTAssertEqual(theme.layout.disclaimerTextAlign, .trailing)
    }

    func test_disclaimerTextAlign_invalidValueDefaultsToCenter() {
        var theme = ConciergeTheme()

        CSSKeyMapper.apply(cssKey: "--disclaimer-text-align", cssValue: "invalid", to: &theme)

        XCTAssertEqual(theme.layout.disclaimerTextAlign, .center)
    }
    
    func test_inputBorderRadiusMobile_setsLayoutValues() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "input-border-radius-mobile"
        let cssValue = "18px"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.layout.inputBorderRadius, CGFloat(18))
    }
    
    func test_inputBorderRadiusDesktop_isIgnored() {
        // Given
        var theme = ConciergeTheme()
        let originalRadius = theme.layout.inputBorderRadius
        let cssKey = "input-border-radius"
        let cssValue = "25px"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.layout.inputBorderRadius, originalRadius)
    }
    
    func test_inputHeightMobile_setsLayoutValues() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "input-height-mobile"
        let cssValue = "64px"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(Int(theme.layout.inputHeight), 64)
    }
    
    func test_inputHeightDesktop_isIgnored() {
        // Given
        var theme = ConciergeTheme()
        let originalHeight = theme.layout.inputHeight
        let cssKey = "input-height"
        let cssValue = "80px"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.layout.inputHeight, originalHeight)
    }
    
    func test_messagePadding_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "message-padding"
        let cssValue = "8px 16px"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.layout.messagePadding.top, CGFloat(8))
        XCTAssertEqual(theme.layout.messagePadding.bottom, CGFloat(8))
        XCTAssertEqual(theme.layout.messagePadding.leading, CGFloat(16))
        XCTAssertEqual(theme.layout.messagePadding.trailing, CGFloat(16))
        XCTAssertNil(theme.layout.agentMessagePadding)
    }

    func test_agentMessagePadding_defaultLayout_preservesLegacyPadding() {
        let layout = ConciergeLayout()
        XCTAssertNil(layout.agentMessagePadding)
        XCTAssertEqual(layout.messagePadding, ConciergePadding(vertical: 8, horizontal: 16))
        XCTAssertEqual(layout.resolvedMessagePadding(isUserMessage: false, hasAgentIcon: true),
                       ConciergePadding(vertical: 8, horizontal: 0))
        XCTAssertEqual(layout.resolvedMessagePadding(isUserMessage: false, hasAgentIcon: false), layout.messagePadding)
        XCTAssertEqual(layout.resolvedMessagePadding(isUserMessage: true, hasAgentIcon: true), layout.messagePadding)
    }

    func test_messagePadding_existingCustomerTheme_preservesAgentAndUserPadding() {
        var theme = ConciergeTheme()
        CSSKeyMapper.apply(cssKey: "message-padding", cssValue: "10px 10px", to: &theme)

        XCTAssertEqual(theme.layout.resolvedMessagePadding(isUserMessage: false, hasAgentIcon: true),
                       ConciergePadding(vertical: 10, horizontal: 0))
        XCTAssertEqual(theme.layout.resolvedMessagePadding(isUserMessage: true, hasAgentIcon: true),
                       ConciergePadding(all: 10))
        XCTAssertEqual(theme.layout.resolvedMessagePadding(isUserMessage: false, hasAgentIcon: false),
                       ConciergePadding(all: 10))
    }

    func test_agentMessagePadding_mapsAllEdgesWithoutChangingUserPadding() {
        var theme = ConciergeTheme()
        CSSKeyMapper.apply(cssKey: "message-padding", cssValue: "10px", to: &theme)
        CSSKeyMapper.apply(cssKey: "agent-message-padding", cssValue: "2px 4px 6px 8px", to: &theme)

        let expected = ConciergePadding(top: 2, bottom: 6, leading: 8, trailing: 4)
        XCTAssertEqual(theme.layout.agentMessagePadding, expected)
        XCTAssertEqual(theme.layout.resolvedMessagePadding(isUserMessage: false, hasAgentIcon: true), expected)
        XCTAssertEqual(theme.layout.resolvedMessagePadding(isUserMessage: false, hasAgentIcon: false), expected)
        XCTAssertEqual(theme.layout.resolvedMessagePadding(isUserMessage: true, hasAgentIcon: true), ConciergePadding(all: 10))
        XCTAssertEqual(theme.layout.resolvedMessagePadding(isUserMessage: true, hasAgentIcon: false), ConciergePadding(all: 10))
    }

    func test_agentMessagePadding_explicitZeroOverridesAndCanBeCleared() {
        var layout = ConciergeLayout(messagePadding: ConciergePadding(all: 10),
                                     agentMessagePadding: ConciergePadding(all: 0))
        XCTAssertEqual(layout.resolvedMessagePadding(isUserMessage: false, hasAgentIcon: true), ConciergePadding(all: 0))
        XCTAssertEqual(layout.resolvedMessagePadding(isUserMessage: false, hasAgentIcon: false), ConciergePadding(all: 0))

        layout.agentMessagePadding = nil
        XCTAssertEqual(layout.resolvedMessagePadding(isUserMessage: false, hasAgentIcon: true),
                       ConciergePadding(vertical: 10, horizontal: 0))
        XCTAssertEqual(layout.resolvedMessagePadding(isUserMessage: false, hasAgentIcon: false), ConciergePadding(all: 10))
    }

    func test_messagePadding_asymmetricVerticalPaddingIsPreservedBesideIcon() {
        let layout = ConciergeLayout(messagePadding: ConciergePadding(top: 2, bottom: 6, leading: 8, trailing: 4))
        XCTAssertEqual(layout.resolvedMessagePadding(isUserMessage: false, hasAgentIcon: true),
                       ConciergePadding(top: 2, bottom: 6, leading: 0, trailing: 0))
    }
    
    func test_inputBoxShadow_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "input-box-shadow"
        let cssValue = "0 4px 16px 0 #00000029"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.layout.inputBoxShadow.offsetX, CGFloat(0))
        XCTAssertEqual(theme.layout.inputBoxShadow.offsetY, CGFloat(4))
        XCTAssertEqual(theme.layout.inputBoxShadow.blurRadius, CGFloat(16))
        XCTAssertTrue(theme.layout.inputBoxShadow.isEnabled)
    }
    
    func test_messageMaxWidth_100Percent_mapsToNil() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "message-max-width"
        let cssValue = "100%"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertNil(theme.layout.messageMaxWidth)
    }
    
    func test_messageMaxWidth_pxValue_mapsToCGFloat() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "message-max-width"
        let cssValue = "768px"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertNotNil(theme.layout.messageMaxWidth)
        XCTAssertEqual(theme.layout.messageMaxWidth!, 768, accuracy: 0.0001)
    }

    func test_markdownBlockSpacing_mapsToLayout() {
        var theme = ConciergeTheme()

        CSSKeyMapper.apply(
            cssKey: "markdown-block-spacing",
            cssValue: "19.09375px",
            to: &theme
        )

        XCTAssertEqual(theme.layout.markdownBlockSpacing ?? -1, 19.09375, accuracy: 0.0001)
    }

    func test_citationsTextFontWeight_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "citations-text-font-weight"
        let cssValue = "700"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.layout.citationsTextFontWeight, CodableFontWeight.bold)
    }
    
    // MARK: - Multiple Property Mapping Tests
    
    func test_welcomeInputOrder_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "welcome-input-order"
        let cssValue = "3"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.layout.welcomeInputOrder, 3)
    }
    
    func test_welcomeCardsOrder_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "welcome-cards-order"
        let cssValue = "2"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.layout.welcomeCardsOrder, 2)
    }
    
    // MARK: - Edge Cases
    
    func test_unknownKey_isSilentlyIgnored() {
        // Given
        var theme = ConciergeTheme()
        let originalInputHeight = theme.layout.inputHeight
        let cssKey = "unknown-css-key"
        let cssValue = "some value"
        
        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)
        
        // Then
        XCTAssertEqual(theme.layout.inputHeight, originalInputHeight)
    }
    
    func test_inputOutlineColor_solidColor_setsValue() {
        // Given
        var theme = ConciergeTheme()
        let cssKey = "input-outline-color"
        let cssValue = "#4B75FF"

        // When
        CSSKeyMapper.apply(cssKey: cssKey, cssValue: cssValue, to: &theme)

        // Then
        XCTAssertEqual(theme.colors.input.outline?.color.toHexString(), "#4B75FF")
        XCTAssertNil(theme.colors.input.outlineGradient)
    }

    func test_inputOutlineColor_legacyLinearGradientString_ignoredRatherThanMisparsed() {
        // Regression test: a legacy "linear-gradient(...)" value must not fall through to
        // CSSValueConverter.parseColor, which would silently produce Color.fromHexString's
        // default fallback (systemBackground) instead of leaving the border unset.
        var theme = ConciergeTheme()

        CSSKeyMapper.apply(cssKey: "input-outline-color", cssValue: "linear-gradient(to right, #000, #fff)", to: &theme)

        XCTAssertNil(theme.colors.input.outline)
    }

    func test_inputOutlineGradient_startEndAndAngleKeys_buildOneGradient() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "input-outline-gradient-start-color", cssValue: "#12B0A0", to: &theme)
        CSSKeyMapper.apply(cssKey: "input-outline-gradient-end-color", cssValue: "#6DD3C4", to: &theme)
        CSSKeyMapper.apply(cssKey: "input-outline-gradient-angle", cssValue: "90deg", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.input.outlineGradient?.startColor.color.toHexString(), "#12B0A0")
        XCTAssertEqual(theme.colors.input.outlineGradient?.endColor.color.toHexString(), "#6DD3C4")
        XCTAssertEqual(theme.colors.input.outlineGradient?.angle, 90)
    }

    func test_inputOutlineGradient_angleOmitted_defaultsTo180() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "input-outline-gradient-start-color", cssValue: "#12B0A0", to: &theme)
        CSSKeyMapper.apply(cssKey: "input-outline-gradient-end-color", cssValue: "#6DD3C4", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.input.outlineGradient?.angle, 180)
    }

    func test_inputOutlineGradient_onlyStartColorSet_isNotRenderable() {
        // Regression test: a theme that only ever sets one side of a gradient key trio (ex: a
        // customer sets --input-outline-gradient-start-color but never the end color) must not
        // render as a half-clear gradient -- see ConciergeGradient.isRenderable.
        var theme = ConciergeTheme()

        CSSKeyMapper.apply(cssKey: "input-outline-gradient-start-color", cssValue: "#12B0A0", to: &theme)

        XCTAssertNotNil(theme.colors.input.outlineGradient)
        XCTAssertFalse(theme.colors.input.outlineGradient?.isRenderable ?? true)
    }

    func test_inputMicIconGradient_startEndKeys_buildOneGradient() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "input-mic-icon-gradient-start-color", cssValue: "#12B0A0", to: &theme)
        CSSKeyMapper.apply(cssKey: "input-mic-icon-gradient-end-color", cssValue: "#6DD3C4", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.input.micIconGradient?.startColor.color.toHexString(), "#12B0A0")
        XCTAssertEqual(theme.colors.input.micIconGradient?.endColor.color.toHexString(), "#6DD3C4")
    }

    func test_inputSendArrowBackgroundGradient_startEndKeys_buildOneGradient() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "input-send-arrow-background-gradient-start-color", cssValue: "#12B0A0", to: &theme)
        CSSKeyMapper.apply(cssKey: "input-send-arrow-background-gradient-end-color", cssValue: "#6DD3C4", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.input.sendArrowBackgroundGradient?.startColor.color.toHexString(), "#12B0A0")
        XCTAssertEqual(theme.colors.input.sendArrowBackgroundGradient?.endColor.color.toHexString(), "#6DD3C4")
    }

    func test_inputMicIconGradientAngle_setAlone_createsGradientWithClearColors() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "input-mic-icon-gradient-angle", cssValue: "45deg", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.input.micIconGradient?.angle, 45)
        XCTAssertEqual(theme.colors.input.micIconGradient?.startColor.color.toHexString(), Color.clear.toHexString())
        XCTAssertEqual(theme.colors.input.micIconGradient?.endColor.color.toHexString(), Color.clear.toHexString())
    }

    func test_inputSendArrowBackgroundGradientAngle_setAlone_createsGradientWithClearColors() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "input-send-arrow-background-gradient-angle", cssValue: "45deg", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.input.sendArrowBackgroundGradient?.angle, 45)
        XCTAssertEqual(theme.colors.input.sendArrowBackgroundGradient?.startColor.color.toHexString(), Color.clear.toHexString())
        XCTAssertEqual(theme.colors.input.sendArrowBackgroundGradient?.endColor.color.toHexString(), Color.clear.toHexString())
    }

    func test_inputMicWaveformGradient_startEndAndAngleKeys_buildOneGradient() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "input-mic-waveform-gradient-start-color", cssValue: "#00F5D4", to: &theme)
        CSSKeyMapper.apply(cssKey: "input-mic-waveform-gradient-end-color", cssValue: "#003D33", to: &theme)
        CSSKeyMapper.apply(cssKey: "input-mic-waveform-gradient-angle", cssValue: "to right", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.input.micWaveformGradient?.startColor.color.toHexString(), "#00F5D4")
        XCTAssertEqual(theme.colors.input.micWaveformGradient?.endColor.color.toHexString(), "#003D33")
        XCTAssertEqual(theme.colors.input.micWaveformGradient?.angle, 90)
    }

    func test_inputMicWaveformGradient_angleOmitted_defaultsTo180() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "input-mic-waveform-gradient-start-color", cssValue: "#00F5D4", to: &theme)
        CSSKeyMapper.apply(cssKey: "input-mic-waveform-gradient-end-color", cssValue: "#003D33", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.input.micWaveformGradient?.angle, 180)
    }

    // MARK: - Product Card Color Mapping Tests

    func test_productCardBackgroundColor_mapsToProductCardColors() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-background-color", cssValue: "#F5F5F5", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.productCard.backgroundColor!.color.toHexString(), "#F5F5F5")
    }

    func test_productCardTitleColor_mapsToProductCardColors() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-title-color", cssValue: "#292929", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.productCard.titleColor.color.toHexString(), "#292929")
    }

    func test_productCardSubtitleColor_mapsToProductCardColors() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-subtitle-color", cssValue: "#6E6E6E", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.productCard.subtitleColor.color.toHexString(), "#6E6E6E")
    }

    func test_productCardPriceColor_mapsToProductCardColors() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-price-color", cssValue: "#000000", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.productCard.priceColor.color.toHexString(), "#000000")
    }

    func test_productCardWasPriceColor_mapsToProductCardColors() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-was-price-color", cssValue: "#6E6E6E", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.productCard.wasPriceColor.color.toHexString(), "#6E6E6E")
    }

    func test_productCardBadgeTextColor_mapsToProductCardColors() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-badge-text-color", cssValue: "#FFFFFF", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.productCard.badgeTextColor.color.toHexString(), "#FFFFFF")
    }

    func test_productCardBadgeBackgroundColor_mapsToProductCardColors() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-badge-background-color", cssValue: "#000000", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.productCard.badgeBackgroundColor.color.toHexString(), "#000000")
    }

    func test_productCardOutlineColor_mapsToProductCardColors() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-outline-color", cssValue: "#00000000", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.productCard.outlineColor.color.toHexString(), "#00000000")
    }

    func test_productCardCtaButtonBackgroundColor_mapsToProductCardCtaButtonColors() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-cta-button-background-color", cssValue: "#BB5811", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.productCardCtaButton.background.color.toHexString(), "#BB5811")
    }

    func test_productCardCtaButtonTextColor_mapsToProductCardCtaButtonColors() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-cta-button-text-color", cssValue: "#FFFFFF", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.productCardCtaButton.text.color.toHexString(), "#FFFFFF")
    }

    func test_productCardSecondaryCtaButtonBackgroundColor_mapsToSecondaryColors() {
        var theme = ConciergeTheme()

        CSSKeyMapper.apply(cssKey: "product-card-secondary-cta-button-background-color", cssValue: "#101820", to: &theme)

        XCTAssertEqual(theme.colors.productCardSecondaryCtaButton.background.color.toHexString(), "#101820")
    }

    func test_productCardSecondaryCtaButtonTextColor_mapsToSecondaryColors() {
        var theme = ConciergeTheme()

        CSSKeyMapper.apply(cssKey: "product-card-secondary-cta-button-text-color", cssValue: "#BB5811", to: &theme)

        XCTAssertEqual(theme.colors.productCardSecondaryCtaButton.text.color.toHexString(), "#BB5811")
    }

    func test_productCardSecondaryCtaButtonBorderColor_mapsToSecondaryColors() {
        var theme = ConciergeTheme()

        CSSKeyMapper.apply(cssKey: "product-card-secondary-cta-button-border-color", cssValue: "#123456", to: &theme)

        XCTAssertEqual(theme.colors.productCardSecondaryCtaButton.border.color.toHexString(), "#123456")
    }

    func test_productCardSecondaryCtaButtonBorderWidth_mapsToLayout() {
        var theme = ConciergeTheme()

        CSSKeyMapper.apply(cssKey: "product-card-secondary-cta-button-border-width", cssValue: "2px", to: &theme)

        XCTAssertEqual(theme.layout.productCardSecondaryCtaButtonBorderWidth, 2)
    }

    // MARK: - Product Card Layout Mapping Tests

    func test_productCardTitleFontSize_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-title-font-size", cssValue: "16px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardTitleFontSize, 16)
    }

    func test_productCardTitleFontWeight_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-title-font-weight", cssValue: "700", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardTitleFontWeight, .bold)
    }

    func test_productCardSubtitleFontSize_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-subtitle-font-size", cssValue: "14px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardSubtitleFontSize, 14)
    }

    func test_productCardSubtitleFontWeight_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-subtitle-font-weight", cssValue: "400", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardSubtitleFontWeight, .regular)
    }

    func test_productCardPriceFontSize_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-price-font-size", cssValue: "18px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardPriceFontSize, 18)
    }

    func test_productCardPriceFontWeight_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-price-font-weight", cssValue: "300", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardPriceFontWeight, .light)
    }

    func test_productCardBadgeFontSize_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-badge-font-size", cssValue: "10px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardBadgeFontSize, 10)
    }

    func test_productCardBadgeFontWeight_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-badge-font-weight", cssValue: "600", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardBadgeFontWeight, .semibold)
    }

    func test_productCardWasPriceTextPrefix_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-was-price-text-prefix", cssValue: "Previously ", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardWasPriceTextPrefix, "Previously ")
    }

    func test_productCardWasPriceFontSize_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-was-price-font-size", cssValue: "11px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardWasPriceFontSize, 11)
    }

    func test_productCardWasPriceFontWeight_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-was-price-font-weight", cssValue: "400", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardWasPriceFontWeight, .regular)
    }

    func test_productCardWidth_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-width", cssValue: "220px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardWidth, 220)
    }

    func test_productCardMinHeight_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-min-height", cssValue: "240px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardMinHeight, 240)
    }

    func test_productCardMaxHeight_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-max-height", cssValue: "360px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardMaxHeight, 360)
    }

    /// Unset by default, like every other optional layout token, leaving the card to apply its own
    /// two-line default. A theme that never sets the key therefore clamps exactly as it did before
    /// the key existed.
    func test_productCardDescriptionMaxLines_defaultsToUnset() {
        XCTAssertNil(ConciergeTheme().layout.productCardDescriptionMaxLines)
    }

    func test_productCardDescriptionMaxLines_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-description-max-lines", cssValue: "6", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardDescriptionMaxLines, 6)
    }

    /// `none` is not a supported clamp value, so it leaves the token unset and the card keeps its
    /// own default rather than rendering an unbounded description.
    func test_productCardDescriptionMaxLines_none_mapsToNil() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-description-max-lines", cssValue: "none", to: &theme)

        // Then
        XCTAssertNil(theme.layout.productCardDescriptionMaxLines)
    }

    /// Zero, negatives and junk are all meaningless as a line clamp; each must leave the token
    /// unset rather than being passed through, since a `lineLimit(0)` renders nothing at all.
    func test_productCardDescriptionMaxLines_invalidValues_mapToNil() {
        for value in ["0", "-3", "abc", ""] {
            // Given
            var theme = ConciergeTheme()

            // When
            CSSKeyMapper.apply(cssKey: "product-card-description-max-lines", cssValue: value, to: &theme)

            // Then
            XCTAssertNil(theme.layout.productCardDescriptionMaxLines, "expected nil for \(value.isEmpty ? "empty string" : value)")
        }
    }

    func test_productImageWidth_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-image-width", cssValue: "190px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productImageWidth, 190)
    }

    func test_productImageHeight_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-image-height", cssValue: "190px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productImageHeight, 190)
    }

    func test_productImageScale_fit_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-image-scale", cssValue: "fit", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productImageScale, .fit)
    }

    func test_productImageScale_fill_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-image-scale", cssValue: "fill", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productImageScale, .fill)
    }

    func test_productImageScale_invalid_defaultsToFill() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-image-scale", cssValue: "bogus", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productImageScale, .fill)
    }

    func test_productCardTextSpacing_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-text-spacing", cssValue: "10px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardTextSpacing, 10)
    }

    func test_productCardTextTopPadding_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-text-top-padding", cssValue: "24px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardTextTopPadding, 24)
    }

    func test_productCardTextBottomPadding_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-text-bottom-padding", cssValue: "14px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardTextBottomPadding, 14)
    }

    func test_productCardTextHorizontalPadding_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-text-horizontal-padding", cssValue: "16px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardTextHorizontalPadding, 16)
    }

    func test_productCardCarouselSpacing_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-carousel-spacing", cssValue: "16px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardCarouselSpacing, 16)
    }

    func test_productCardCarouselHorizontalPadding_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-carousel-horizontal-padding", cssValue: "8px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardCarouselHorizontalPadding, 8)
    }

    func test_productCardCtaButtonBorderRadius_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-cta-button-border-radius", cssValue: "24px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardCtaButtonBorderRadius, 24)
    }

    func test_productCardCtaButtonHorizontalPadding_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-cta-button-horizontal-padding", cssValue: "20px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardCtaButtonHorizontalPadding, 20)
    }

    func test_productCardCtaButtonVerticalPadding_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-cta-button-vertical-padding", cssValue: "10px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardCtaButtonVerticalPadding, 10)
    }

    func test_productCardCtaButtonFontSize_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-cta-button-font-size", cssValue: "13px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardCtaButtonFontSize, 13)
    }

    func test_productCardCtaButtonFontWeight_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-cta-button-font-weight", cssValue: "700", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardCtaButtonFontWeight, .bold)
    }

    func test_productCardTitleSubtitleSpacing_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-title-subtitle-spacing", cssValue: "6px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardTitleSubtitleSpacing, 6)
    }

    func test_productCardSectionSpacing_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-section-spacing", cssValue: "12px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardSectionSpacing, 12)
    }

    func test_productCardPriceSpacing_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "product-card-price-spacing", cssValue: "4px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.productCardPriceSpacing, 4)
    }

    // MARK: - CTA Button Color Mapping Tests

    func test_ctaButtonBackgroundColor_mapsToCtaButtonColors() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "cta-button-background-color", cssValue: "#EDEDED", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.ctaButton.background.color.toHexString(), "#EDEDED")
    }

    func test_ctaButtonTextColor_mapsToCtaButtonColors() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "cta-button-text-color", cssValue: "#191F1C", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.ctaButton.text.color.toHexString(), "#191F1C")
    }

    func test_ctaButtonIconColor_mapsToCtaButtonColors() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "cta-button-icon-color", cssValue: "#161313", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.ctaButton.iconColor.color.toHexString(), "#161313")
    }

    // MARK: - CTA Button Layout Mapping Tests

    func test_ctaButtonBorderRadius_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "cta-button-border-radius", cssValue: "99px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.ctaButtonBorderRadius, 99)
    }

    func test_ctaButtonHorizontalPadding_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "cta-button-horizontal-padding", cssValue: "16px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.ctaButtonHorizontalPadding, 16)
    }

    func test_ctaButtonVerticalPadding_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "cta-button-vertical-padding", cssValue: "12px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.ctaButtonVerticalPadding, 12)
    }

    func test_ctaButtonFontSize_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "cta-button-font-size", cssValue: "14px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.ctaButtonFontSize, 14)
    }

    func test_ctaButtonFontWeight_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "cta-button-font-weight", cssValue: "400", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.ctaButtonFontWeight, .regular)
    }

    func test_ctaButtonIconSize_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "cta-button-icon-size", cssValue: "16px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.ctaButtonIconSize, 16)
    }

    // MARK: - Agent Icon Layout Mapping Tests

    func test_agentIconSize_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "agent-icon-size", cssValue: "44px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.agentIconSize, CGFloat(44))
    }

    func test_agentIconSpacing_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "agent-icon-spacing", cssValue: "8px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.agentIconSpacing, CGFloat(8))
    }

    // MARK: - Prompt Suggestions CSS Key Tests

    func test_colorContainer_mapsToColors() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "color-container", cssValue: "#F0F0F0", to: &theme)

        // Then
        XCTAssertNotNil(theme.colors.primary.container)
        XCTAssertEqual(theme.colors.primary.container?.color.toHexString(), "#F0F0F0")
    }

    func test_suggestionBackgroundColor_mapsToColors() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "suggestion-background-color", cssValue: "#F0F0F0", to: &theme)

        // Then
        XCTAssertNotNil(theme.colors.promptSuggestion.backgroundColor)
        XCTAssertEqual(theme.colors.promptSuggestion.backgroundColor?.color.toHexString(), "#F0F0F0")
    }

    func test_suggestionTextColor_mapsToColors() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "suggestion-text-color", cssValue: "#131313", to: &theme)

        // Then
        XCTAssertNotNil(theme.colors.promptSuggestion.textColor)
        XCTAssertEqual(theme.colors.promptSuggestion.textColor?.color.toHexString(), "#131313")
    }

    func test_suggestionItemBorderRadius_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "suggestion-item-border-radius", cssValue: "10px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.suggestionItemBorderRadius, 10)
    }

    // MARK: - Thinking Animation Color Mapping Tests

    func test_thinkingDotColor_mapsToThinkingColors() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "thinking-dot-color", cssValue: "#006554", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.thinking.dotColor?.color.toHexString(), "#006554")
    }

    func test_thinkingDotColor_doesNotAffectOtherColors() {
        // Given
        var theme = ConciergeTheme()
        CSSKeyMapper.apply(cssKey: "color-primary", cssValue: "#007BFF", to: &theme)

        // When
        CSSKeyMapper.apply(cssKey: "thinking-dot-color", cssValue: "#006554", to: &theme)

        // Then
        XCTAssertEqual(theme.colors.primary.primary.color.toHexString(), "#007BFF")
        XCTAssertEqual(theme.colors.thinking.dotColor?.color.toHexString(), "#006554")
    }

    // MARK: - Thinking Animation Layout Mapping Tests

    func test_thinkingDotSize_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "thinking-dot-size", cssValue: "10px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.thinkingDotSize, 10)
    }

    func test_thinkingDotSpacing_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "thinking-dot-spacing", cssValue: "6px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.thinkingDotSpacing, 6)
    }

    func test_thinkingBubbleBorderRadius_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "thinking-bubble-border-radius", cssValue: "16px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.thinkingBubbleBorderRadius, 16)
    }

    func test_thinkingBubblePaddingHorizontal_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "thinking-bubble-padding-horizontal", cssValue: "14px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.thinkingBubblePaddingHorizontal, 14)
    }

    func test_thinkingBubblePaddingVertical_mapsToLayout() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "thinking-bubble-padding-vertical", cssValue: "12px", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.thinkingBubblePaddingVertical, 12)
    }

    func test_thinkingDotVerticalAlignment_center_mapsToEnum() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "thinking-dot-vertical-alignment", cssValue: "center", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.thinkingDotVerticalAlignment, .center)
    }

    func test_thinkingDotVerticalAlignment_top_mapsToEnum() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "thinking-dot-vertical-alignment", cssValue: "top", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.thinkingDotVerticalAlignment, .top)
    }

    func test_thinkingDotVerticalAlignment_bottom_mapsToEnum() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "thinking-dot-vertical-alignment", cssValue: "bottom", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.thinkingDotVerticalAlignment, .bottom)
    }

    func test_thinkingDotVerticalAlignment_uppercased_isCaseInsensitive() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "thinking-dot-vertical-alignment", cssValue: "TOP", to: &theme)

        // Then
        XCTAssertEqual(theme.layout.thinkingDotVerticalAlignment, .top)
    }

    func test_thinkingDotVerticalAlignment_invalid_mapsToNil() {
        // Given
        var theme = ConciergeTheme()

        // When
        CSSKeyMapper.apply(cssKey: "thinking-dot-vertical-alignment", cssValue: "left", to: &theme)

        // Then
        XCTAssertNil(theme.layout.thinkingDotVerticalAlignment)
    }
}

private final class UnknownCSSKeyLogging: NSObject, Logging {
    private let lock = NSLock()
    private var recordedMessages: [String] = []

    var messages: [String] {
        lock.lock()
        defer { lock.unlock() }
        return recordedMessages
    }

    func log(level: LogLevel, label: String, message: String) {
        guard level == .debug, message.hasPrefix("Unknown CSS key ") else { return }
        lock.lock()
        recordedMessages.append(message)
        lock.unlock()
    }
}
