import 'composition_guide.dart';

/// Composition guide, English edition (translated from the zh-TW original).
const compositionGuideEn = CompositionGuide(
  title: 'How to frame a good shot',
  intro: 'Same place, same pose: whether the photo looks good often comes down to how the frame is cut. Decide on the subject first, then how big the person is and where they go, and finally avoid a few common mistakes.',
  sections: [
    GuideSection(
      id: 'subject',
      title: 'Decide on the subject first',
      intro: 'Composition has one job: make the viewer see what you want them to see at first glance.',
      tips: [
        GuideTip(
          title: 'Person, scenery, or both',
          body: 'Decide before you shoot. If the person is the subject, make them big. If the scenery is, the person can be a small accent. If both, give each one side of the frame.',
        ),
        GuideTip(
          title: 'Then pick size and placement',
          body: 'Once the subject is set, the shot types and composition rules below have something to follow. Check the viewfinder once from the tripod before you pose.',
        ),
      ],
    ),
    GuideSection(
      id: 'framing',
      title: 'Shot types: where to cut',
      intro: 'Six shot types, from close-up to environmental portrait. Each has a purpose and a place you must not cut.',
      tips: [
        GuideTip(
          title: 'Close-up: shoulders and up',
          body: 'Magnifies the face and details, so manage your expression. Never cut right at the neck; a floating head looks odd.',
        ),
        GuideTip(
          title: 'Half body: waist and up',
          body: 'Best for personality and emotion. Watch the face and hands. Do not cut at the hips, or the torso looks stretched.',
        ),
        GuideTip(
          title: 'Three-quarter: thighs and up',
          body: 'Feels close and tells a story, so mind the whole pose. Do not cut at the knees, or the body reads as two equal halves.',
        ),
        GuideTip(
          title: 'Nine-tenths: mid-calf',
          body: 'Also called a small full body. It hides real height. Cut at mid-calf, never at the ankles.',
        ),
        GuideTip(
          title: 'Full body: head to toe',
          body: 'Shows the figure, the pose and the outfit. Head and feet must both be fully inside the frame.',
        ),
        GuideTip(
          title: 'Environmental: big scene, small person',
          body: 'The person blends into a wide view. Use it to say where you are; it makes a good first photo in a set.',
        ),
        GuideTip(
          title: 'Rule: never cut at a joint',
          body: 'Neck, elbows, wrists, hips, knees and ankles should never be the frame edge. Cut mid-thigh, mid-upper-arm or mid-calf instead.',
        ),
      ],
    ),
    GuideSection(
      id: 'rules',
      title: 'Eight composition rules',
      intro: 'Get the rule of thirds right first. Use the others as the location offers them.',
      tips: [
        GuideTip(
          title: 'Rule of thirds',
          body: 'Turn on the grid in the capture view, put the person on a line and the face or eyes at one of the four crossings instead of rigidly in the centre; the frame breathes more. It is the simplest and hardest to get wrong.',
        ),
        GuideTip(
          title: 'Horizon and negative space',
          body: 'Put the sea or land horizon in the top or bottom third, never across the middle. Leave a wide stretch of sky, sea or grass around the person so the frame can breathe.',
        ),
        GuideTip(
          title: 'Foreground',
          body: 'Put flowers, leaves, a railing or a doorway just in front of the lens, focus on the person and let the foreground blur. It adds depth and a peeking, story-like feel.',
        ),
        GuideTip(
          title: 'Symmetry and background lines',
          body: 'With railings, columns or buildings, stand between the lines and the frame feels steady. Lines must be straight; a slight tilt shows.',
        ),
        GuideTip(
          title: 'Frame within a frame',
          body: 'Use an arch, window, doorway or branches to frame the person; eyes go straight to the subject. Half a frame works too.',
        ),
        GuideTip(
          title: 'Centred',
          body: 'Usually avoid the centre, but when the background itself is symmetrical (a corridor, a road, a building) dead centre is the strongest spot. Left and right must truly match.',
        ),
        GuideTip(
          title: 'Leading lines',
          body: 'Roads, riverbanks, stairs and railings pull the eye along. Point them at the person and the photo gains direction.',
        ),
        GuideTip(
          title: 'Scale and big scenes',
          body: 'Not every portrait needs a big person. In front of a grand landscape, a small figure shows the scale better.',
        ),
      ],
    ),
    GuideSection(
      id: 'angle',
      title: 'Camera height and angle',
      intro: 'The tripod height is the lens angle. The same pose feels completely different a little higher or lower.',
      tips: [
        GuideTip(
          title: 'Low angle: lens below the waist',
          body: 'Lower the tripod below waist height and tilt slightly up. Legs look longer, the figure taller and more commanding. The usual choice for full body.',
        ),
        GuideTip(
          title: 'Eye level: lens between chest and eyes',
          body: 'The most natural proportions, good for half and three-quarter shots. For seated poses bring the lens down to eye level rather than shooting from above.',
        ),
        GuideTip(
          title: 'High angle: lens above the head',
          body: 'The face looks smaller and the eyes bigger, playful and cute, but the legs shorten. Good for close-ups and half body; watch proportions for full body.',
        ),
        GuideTip(
          title: 'Match the proportion',
          body: 'With a low-angle full body, keep the feet near the bottom edge. With a high angle, place the person toward the top and leave a little ground below as negative space.',
        ),
      ],
    ),
    GuideSection(
      id: 'color',
      title: 'Outfit and scene colours',
      intro: 'Look at the dominant colour of the scene before choosing what to wear. After composition, colour affects the look the most.',
      tips: [
        GuideTip(
          title: 'Contrast',
          body: 'Against a plain background (white wall, snow, grey street), wear red or deep blue and the subject pops.',
        ),
        GuideTip(
          title: 'Complementary',
          body: 'Red with green, orange with blue: the colours lift each other and add tension. Red in front of greenery is the classic.',
        ),
        GuideTip(
          title: 'Same family',
          body: 'Pink outfits in a pink flower field, browns among autumn leaves: harmonious and soft.',
        ),
        GuideTip(
          title: 'Avoid clashing',
          body: 'If the background is busy, wear something plain. If the outfit is busy, find a simpler background.',
        ),
      ],
    ),
    GuideSection(
      id: 'mistakes',
      title: 'Common mistakes',
      intro: 'A three-second check before shooting saves editing later.',
      tips: [
        GuideTip(
          title: 'Cutting at a joint',
          body: 'A frame edge right at the wrist, knee or ankle feels wrong. Give a little more room and cut mid-limb.',
        ),
        GuideTip(
          title: 'Things growing out of the head',
          body: 'A pole, lamp or trunk sprouting from the top of the head. Step one pace left or right before shooting.',
        ),
        GuideTip(
          title: 'Tilted horizon',
          body: 'A crooked sea line or building edge is obvious. Align with the grid when shooting; it can also be straightened afterwards.',
        ),
        GuideTip(
          title: 'Too much floor',
          body: 'In a full-body shot keep the feet near the bottom edge. Do not leave a large patch of ground under them.',
        ),
      ],
    ),
    GuideSection(
      id: 'orientation',
      title: 'Portrait or landscape',
      intro: 'When unsure, take one of each and choose later.',
      tips: [
        GuideTip(
          title: 'Portrait',
          body: 'For one person, full or half body, portrait shows the figure better. It is also the default in tripod mode.',
        ),
        GuideTip(
          title: 'Landscape',
          body: 'To show the surroundings, two or more people, or a big scene, landscape fits better.',
        ),
        GuideTip(
          title: 'Rules can be broken',
          body: 'These rules help you get steady shots quickly. Once familiar, place the person right at the edge on purpose for tension. The point is to choose consciously, not shoot at random.',
        ),
      ],
    ),
  ],
);
