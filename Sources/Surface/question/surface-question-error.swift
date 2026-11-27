import Foundation

public extension SurfaceQuestion {
    enum Error: Swift.Error, Sendable, LocalizedError, Equatable {
        case emptyPrompt
        case emptyChoices
        case duplicateChoiceID(String)
        case invalidChoiceID(String)
        case emptyChoiceLabel(String)
        case unknownDefaultChoiceID(String)
        case invalidSelectionBounds(minimum: Int, maximum: Int?)
        case invalidTextBounds(minimum: Int?, maximum: Int?)
        case emptyConfirmationLabel
        case emptyForm
        case duplicateFieldID(String)
        case invalidFieldID(String)
        case emptyFieldLabel(String)
        case answerKindMismatch
        case emptyTextAnswer
        case textTooShort(Int)
        case textTooLong(Int)
        case unknownChoiceID(String)
        case customValueNotAllowed
        case emptyCustomValue
        case tooFewSelections(Int)
        case tooManySelections(Int)
        case unknownFieldID(String)
        case requiredInputCannotBeSkipped
        case missingRequiredField(String)

        public var errorDescription: String? {
            switch self {
            case .emptyPrompt:
                return "User input request requires a non-empty prompt."
            case .emptyChoices:
                return "Choice input requires at least one choice."
            case .duplicateChoiceID(let id):
                return "Choice id '\(id)' appears more than once."
            case .invalidChoiceID(let id):
                return "Choice id '\(id)' must be non-empty and must not contain surrounding whitespace."
            case .emptyChoiceLabel(let id):
                return "Choice '\(id)' requires a non-empty label."
            case .unknownDefaultChoiceID(let id):
                return "Default choice id '\(id)' is not present in the declared choices."
            case .invalidSelectionBounds(let minimum, let maximum):
                if let maximum {
                    return "Selection bounds are invalid: minimum \(minimum), maximum \(maximum)."
                }
                return "Selection minimum must not be negative: \(minimum)."
            case .invalidTextBounds(let minimum, let maximum):
                return "Text length bounds are invalid: minimum \(String(describing: minimum)), maximum \(String(describing: maximum))."
            case .emptyConfirmationLabel:
                return "Confirmation labels must be non-empty."
            case .emptyForm:
                return "Form input requires at least one field."
            case .duplicateFieldID(let id):
                return "Form field id '\(id)' appears more than once."
            case .invalidFieldID(let id):
                return "Form field id '\(id)' must be non-empty and must not contain surrounding whitespace."
            case .emptyFieldLabel(let id):
                return "Form field '\(id)' requires a non-empty label."
            case .answerKindMismatch:
                return "Answer kind does not match requested input kind."
            case .emptyTextAnswer:
                return "Text answer must not be empty."
            case .textTooShort(let minimum):
                return "Text answer must contain at least \(minimum) character(s)."
            case .textTooLong(let maximum):
                return "Text answer must contain at most \(maximum) character(s)."
            case .unknownChoiceID(let id):
                return "Unknown choice id '\(id)'."
            case .customValueNotAllowed:
                return "Custom values are not allowed for this choice."
            case .emptyCustomValue:
                return "Custom choice value must not be empty."
            case .tooFewSelections(let minimum):
                return "Expected at least \(minimum) selected choice(s)."
            case .tooManySelections(let maximum):
                return "Expected at most \(maximum) selected choice(s)."
            case .unknownFieldID(let id):
                return "Unknown form field id '\(id)'."
            case .requiredInputCannotBeSkipped:
                return "Required user input cannot be skipped."
            case .missingRequiredField(let id):
                return "Required form field '\(id)' is missing."
            }
        }
    }
}
