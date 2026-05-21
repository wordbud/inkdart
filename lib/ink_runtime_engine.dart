/// Loads compiled Ink stories (JSON) and drives them interactively.
///
/// Construct a [RuntimeStory] from compiled JSON via
/// [RuntimeStory.fromJson], then alternate between [RuntimeStory.continue_]
/// (to read text) and [RuntimeStory.chooseChoiceIndex] (to pick from
/// [RuntimeStory.currentChoices]) until the story ends. Save and restore
/// progress with [RuntimeStory.state] and [RuntimeStory.toJson]. Choice
/// objects exposed to the caller are [RuntimeChoice] instances, and
/// runtime errors in author Ink surface as [RuntimeStoryException].
library;

export 'src/runtime_engine/story.dart' show RuntimeStory;
export 'src/runtime_engine/choice.dart' show RuntimeChoice;
export 'src/runtime_engine/story_exception.dart' show RuntimeStoryException;
