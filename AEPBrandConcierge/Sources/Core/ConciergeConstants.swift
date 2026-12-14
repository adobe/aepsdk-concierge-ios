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

/// Central constants for the Concierge SDK.
///
/// The enum itself and the nested namespaces consumer apps need to register listeners
/// and parse notification events (`EventType`, `ChatInteraction`, `TrackingEvent.XDMType`,
/// `TrackingEvent.EventData.Key`) are `public`. Everything else is `internal`.
public enum ConciergeConstants {
    static let LOG_TAG = "Concierge"
    static let EXTENSION_NAME = "com.adobe.aep.concierge"
    static let EXTENSION_VERSION = "5.12.0-beta.1"
    static let FRIENDLY_NAME = "Brand Concierge"
    static let DEFAULT_TIMEOUT = 3.0
    static let IDENTITY_RESET_WARNING_DELAY_NANOSECONDS: UInt64 = 5_000_000_000

    // MARK: - HTTP

    internal enum ContentTypes {
        static let APPLICATION_JSON = "application/json"
    }

    internal enum AcceptTypes {
        static let TEXT_EVENT_STREAM = "text/event-stream"
    }

    internal enum HTTPMethods {
        static let POST = "POST"
    }

    internal enum HeaderFields {
        static let CONTENT_TYPE = "Content-Type"
        static let ACCEPT = "Accept"
    }

    // MARK: - SDK Events

    public enum EventType {
        public static let concierge = "com.adobe.eventType.concierge"
    }

    /// Values stored under `TrackingEvent.EventData.Key.FEEDBACK_TYPE` for `feedback:submitted` events.
    public enum ChatInteraction {
        public static let POSITIVE = "positive"
        public static let NEGATIVE = "negative"
    }

    internal enum ConciergeSchemas {
        static let JSON_CONTENT = "https://ns.adobe.com/concierge/json-content"
    }

    internal enum EventName {
        static let SHOW_UI = "Show Brand Concierge UI - Request"
        static let SHOW_UI_RESPONSE = "Show Brand Concierge UI - Response"
        static let FEEDBACK = "Brand Concierge - Chat Feedback"
        static let DATA_HANDOFF = "Concierge Data Handoff"
        static let DATA_HANDOFF_RESPONSE = "Concierge Data Handoff Response"
    }

    internal enum EventData {
        enum Key {
            static let CONFIG = "config"
            static let SURFACES = "surfaces"
        }
    }

    /// Keys for the data-handoff event, used internally by `Concierge.sendDataHandoff(...)` and
    /// the extension's listener. Not public - consumer apps go through the wrapper function.
    internal enum DataHandoffEventData {
        enum Key {
            static let PAYLOAD = "dataHandoffEvent"
            static let ACCEPTED = "accepted"
            static let ERROR_CODE = "errorCode"
            static let ERROR_MESSAGE = "errorMessage"
        }
    }

    // MARK: - Server-Sent Events

    internal enum SSE {
        // Intentionally including the space - used to identify data in SSE responses
        static let DATA_PREFIX = "data: "
    }

    internal enum StreamState {
        static let IN_PROGRESS = "in-progress"
        static let COMPLETED = "completed"
    }

    // MARK: - Network Requests

    internal enum Request {
        static let READ_TIMEOUT = 15.0
        static let HTTPS = "https://"

        /// How long a handoff turn may go without producing *any* response before it's abandoned.
        ///
        /// Catches the common hang - a backend that never answers - and fails fast, since there's
        /// nothing to lose by cancelling a turn that has produced nothing. Disarmed by
        /// `ChatController` on the first chunk.
        ///
        /// Kept below `READ_TIMEOUT` on purpose: a handoff is triggered from app UI (a checkout
        /// screen), where a prompt failure the app can act on beats a long silent wait.
        static let DATA_HANDOFF_FIRST_CHUNK_TIMEOUT = 10.0

        /// Hard ceiling on a single data handoff turn, enforced by `ChatController`.
        ///
        /// `READ_TIMEOUT` can't serve this purpose: it's `URLRequest.timeoutInterval`, an
        /// *inactivity* timeout, so a turn that keeps chunking steadily runs indefinitely without
        /// tripping it. This is what makes `sendDataHandoff`'s completion a promise.
        ///
        /// Deliberately generous. Once a turn is streaming, cancelling it throws away a reply the
        /// user was about to see, so this only exists to bound the callback - the fast failure
        /// case is already covered by `DATA_HANDOFF_FIRST_CHUNK_TIMEOUT`.
        static let DATA_HANDOFF_TURN_TIMEOUT = 60.0

        /// Slack between the controller's cap and the event hub's timer, so the controller always
        /// wins the race. Covers the main-actor hop and dispatching the response event.
        static let DATA_HANDOFF_TIMEOUT_MARGIN = 5.0

        /// Budget for the data handoff response event.
        ///
        /// Strictly greater than `DATA_HANDOFF_TURN_TIMEOUT` so the controller reports the real
        /// outcome first. The hub's own `.noResponse` is then a genuine "the extension never
        /// answered" fallback rather than the routine result for a slow turn.
        static var dataHandoffResponseTimeout: TimeInterval {
            DATA_HANDOFF_TURN_TIMEOUT + DATA_HANDOFF_TIMEOUT_MARGIN
        }

        enum EventType {
            static let CONVERSATION_FEEDBACK = "conversation.feedback"
        }

        enum Keys {
            static let EVENTS = "events"
            static let QUERY = "query"
            static let CONVERSATION = "conversation"
            static let SURFACES = "surfaces"
            static let MESSAGE = "message"
            static let XDM = "xdm"
            static let TIMESTAMP = "timestamp"
            static let PLACE_CONTEXT = "placeContext"
            static let LOCAL_TIME = "localTime"
            static let LOCAL_TIMEZONE_OFFSET = "localTimezoneOffset"
            static let IDENTITY_MAP = "identityMap"
            static let ECID = "ECID"
            static let ID = "id"
            static let EVENT_TYPE = "eventType"
            static let CONFIG_ID = "configId"
            static let SESSION_ID = "sessionId"
            static let CONVERSATION_ID = "conversationId"

            enum Consent {
                static let META = "meta"
                static let CONSENT = "consent"
                static let STATE = "state"
                static let ENTRIES = "entries"
                static let VALUE = "value"
                static let MAX_AGE = "maxAge"
                static let KEY = "key"
            }

            enum Feedback {
                static let FEEDBACK = "feedback"
                static let SOURCE = "source"
                static let RAW = "raw"
                static let TEXT = "text"
                static let PURPOSE = "purpose"
                static let RATING = "rating"
                static let SCORE = "score"
                static let CLASSIFICATION = "classification"
                static let REASONS = "reasons"
                static let CONVERSATION_ID = "conversationID"
                static let TURN_ID = "turnID"
            }

            /// Keys for the app-supplied auth token `data` part. See `Values.AuthData` for the `type` value.
            enum AuthData {
                static let DATA = "data"
                static let TYPE = "type"
                static let PAYLOAD = "payload"
                static let TOKEN = "token"
            }

            /// Keys for the `query.conversation.voice` marker of a voice bootstrap. See `Values.VoiceBootstrap` for the `action` value.
            enum VoiceBootstrap {
                static let VOICE = "voice"
                static let ACTION = "action"
            }
        }

        enum Values {
            enum Consent {
                static let MAX_AGE = 15552000 // seconds in 180 days
            }

            enum Feedback {
                static let END_USER = "end-user"
                static let USER_INPUT = "user input"
            }

            enum AuthData {
                static let TYPE_AUTH = "auth"
            }

            enum VoiceBootstrap {
                /// `query.conversation.voice.action` value requesting voice session credentials.
                static let ACTION_START = "start"
            }
        }
    }

    // MARK: - Feedback

    internal enum FeedbackSentimentValue {
        static let THUMBS_DOWN = "Thumbs Down"
        static let THUMBS_UP = "Thumbs Up"
    }

    // MARK: - Shared State

    internal enum SharedState {
        enum Configuration {
            static let NAME = "com.adobe.module.configuration"

            enum Concierge {
                static let SERVER = "concierge.server"
                static let DATASTREAM = "concierge.configId"
                static let REGION = "concierge.region"
            }
        }

        enum EdgeIdentity {
            static let NAME = "com.adobe.edge.identity"
            static let IDENTITY_MAP = "identityMap"
            static let ECID = "ECID"
            static let ID = "id"
        }

        enum Consent {
            static let NAME = "com.adobe.edge.consent"
            static let CONSENTS = "consents"
            static let COLLECT = "collect"
            static let VAL = "val"
        }
    }

    // MARK: - Defaults

    internal enum Defaults {
        static let TITLE = "Concierge"
        static let SUBTITLE = "Powered by Adobe"
        static let CONSENT_VALUE = "y"
        static let MESSAGE = "I'm Concierge - your virtual product expert. I'm here to answer any questions you may have about this product. What can I do for you today?"
        static let MESSAGE_IMAGE = "https://i.ibb.co/0X8R3TG/Messages-24.png"
    }

    // MARK: - Tracking Events

    public enum TrackingEvent {
        internal enum Name {
            static let SESSION_INITIALIZED = "Brand Concierge Session Initialized"
            static let CHAT_OPENED = "Brand Concierge Chat Opened"
            static let CHAT_CLOSED = "Brand Concierge Chat Closed"
            static let CONVERSATION_ENDED = "Brand Concierge Conversation Ended"
            static let QUERY_SUBMITTED = "Brand Concierge Query Submitted"
            static let PROMPT_SUGGESTION_CLICKED = "Brand Concierge Prompt Suggestion Clicked"
            static let WELCOME_PROMPT_SUGGESTION_CLICKED = "Brand Concierge Welcome Prompt Suggestion Clicked"
            static let CARD_CLICKED = "Brand Concierge Card Clicked"
            static let MIC_BUTTON_CLICKED = "Brand Concierge Mic Button Clicked"
            static let RESPONSE_STARTED = "Brand Concierge Response Started"
            static let RESPONSE_COMPLETED = "Brand Concierge Response Completed"
            static let CARDS_RENDERED = "Brand Concierge Cards Rendered"
            static let FEEDBACK_SUBMITTED = "Brand Concierge Feedback Submitted"
            static let DISCLAIMER_LINK_CLICKED = "Brand Concierge Disclaimer Link Clicked"
            static let ERROR_OCCURRED = "Brand Concierge Error Occurred"
            static let CTA_BUTTON_CLICKED = "Brand Concierge CTA Button Clicked"
            static let LINK_CLICKED = "Brand Concierge Link Clicked"
        }

        public enum XDMType {
            public static let SESSION_INITIALIZED = "concierge:session:initialized"
            public static let CHAT_OPENED = "concierge:chat:opened"
            public static let CHAT_CLOSED = "concierge:chat:closed"
            public static let CONVERSATION_ENDED = "concierge:conversation:ended"
            public static let QUERY_SUBMITTED = "concierge:query:submitted"
            public static let PROMPT_SUGGESTION_CLICKED = "concierge:promptSuggestion:clicked"
            public static let WELCOME_PROMPT_SUGGESTION_CLICKED = "concierge:welcomePromptSuggestion:clicked"
            public static let CARD_CLICKED = "concierge:card:clicked"
            public static let MIC_BUTTON_CLICKED = "concierge:micButton:clicked"
            public static let RESPONSE_STARTED = "concierge:response:started"
            public static let RESPONSE_COMPLETED = "concierge:response:completed"
            public static let CARDS_RENDERED = "concierge:cards:rendered"
            public static let FEEDBACK_SUBMITTED = "concierge:feedback:submitted"
            public static let DISCLAIMER_LINK_CLICKED = "concierge:disclaimerLink:clicked"
            public static let ERROR_OCCURRED = "concierge:error:occurred"
            public static let CTA_BUTTON_CLICKED = "concierge:ctaButton:clicked"
            public static let LINK_CLICKED = "concierge:link:clicked"
        }

        public enum EventData {
            public enum Key {
                public static let EVENT_TYPE = "conciergeEventType"
                public static let EPOCH_TIME = "epochTime"
                static let REASON = "reason"
                static let SESSION_ID = "sessionId"
                static let HAD_ACTIVE_TURN = "hadActiveTurn"
                public static let DURATION_MILLIS = "durationMillis"
                public static let QUERY = "query"
                public static let SUGGESTION = "suggestion"
                public static let ELEMENT = "element"
                public static let ELEMENTS = "elements"
                public static let DISPLAY_MODE = "displayMode"
                public static let CONVERSATION_ID = "conversationId"
                public static let INTERACTION_ID = "interactionId"
                public static let FEEDBACK_TYPE = "feedbackType"
                public static let SELECTED_OPTIONS = "selectedOptions"
                public static let NOTES = "notes"
                public static let URL = "url"
                public static let ERROR_MESSAGE = "errorMessage"
                public static let LABEL = "label"
                public static let ORIGIN = "origin"
                public static let XDM_FIELDS = "xdmFields"
            }
        }

        public enum LinkClickOrigin {
            public static let CITATION     = "citation"
            public static let LINK_HINT    = "linkHint"
            public static let INLINE       = "inline"
            public static let PRODUCT_CARD = "productCard"
            public static let DISCLAIMER   = "disclaimer"
            public static let CTA          = "cta"
            public static let PRIVACY_NOTICE = "privacyNotice"
        }
    }

    // MARK: - Session Management

    internal enum Session {
        static let DATA_STORE_NAME = "AEPBrandConcierge.Session"
        static let TTL_SECONDS: TimeInterval = 30 * 60 // 30 minutes

        enum Keys {
            static let SESSION_ID = "sessionId"
            static let LAST_ACTIVITY = "lastActivity"
        }
    }
}
