import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/story/story_color_extractor.dart';
import 'package:hoardlib/core/story/story_share_service.dart';

/// Provides [StoryColorExtractor] for extracting album-art palettes for story cards.
final storyColorExtractorProvider = Provider<StoryColorExtractor>(
  (ref) => const StoryColorExtractor(),
);

/// Provides [StoryShareService] for capturing and sharing story card images.
final storyShareServiceProvider = Provider<StoryShareService>(
  (ref) => const StoryShareService(),
);
