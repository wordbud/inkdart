/// Loads compiled Ink stories (JSON) and drives them interactively.
///
/// Construct a [RuntimeStory] from compiled JSON via
/// [RuntimeStory.fromJson], then alternate between [RuntimeStory.continue_]
/// (to read text) and [RuntimeStory.chooseChoiceIndex] (to pick from
/// [RuntimeStory.currentChoices]) until the story ends. Save and restore
/// progress with [RuntimeStory.state] and [RuntimeStory.toJson]. Choice
/// objects exposed to the caller are [RuntimeChoice] instances, and
/// runtime errors in author Ink surface as [RuntimeStoryException], or reach
/// [RuntimeStory.onError] as an [InkErrorHandler] call with an [InkErrorType]
/// when a handler is set.
library;

export 'src/story.dart' show RuntimeStory;
export 'src/choice.dart' show RuntimeChoice;
export 'src/story_exception.dart' show RuntimeStoryException;
export 'src/error.dart' show InkErrorHandler, InkErrorType;
