import '../../pose_copy.dart';

/// 城市場景 36 個姿勢的英文文案（簡短版，繁體中文為正本）。
const poseCopyEnCity = <String, PoseCopy>{
  'city-steps-tote': PoseCopy(
    name: 'Street steps sit',
    body: PoseBodyCopy(
      head: 'Turn your face to the side and show your profile.',
      shoulders: 'Relax the shoulders and tip the near one slightly forward.',
      hands: 'Hug the canvas tote on your lap with relaxed fingers.',
      waist: 'Sit tall mid-step and twist the waist slightly sideways.',
      legs: 'Knees together, angled to one side, ankles lightly crossed.',
    ),
    camera: 'Tripod about 80 cm high, 3 m below the steps. Use a 10-second timer and burst.',
    framing: 'Full body, you on the left third, step lines leading right.',
    safety: 'Pick wide steps away from the main flow and check they’re dry before sitting.',
  ),
  'city-shop-window': PoseCopy(
    name: 'Window gazing',
    body: PoseBodyCopy(
      head: 'Look at the display with a curious little smile.',
      shoulders: 'Lean the glass-side shoulder slightly forward.',
      hands: 'Touch the glass with fingertips, shopping bag in the other hand.',
      waist: 'Turn the waist toward the window and stand tall.',
      legs: 'Stand sideways, near foot ahead, weight on the back leg.',
    ),
    camera: 'Tripod about 100 cm high, 3 m behind you at 45 degrees. Timer plus burst.',
    framing: 'Full body, you on the right third, watch for glass reflections.',
    safety: 'Touch lightly, and don’t block the walkway or shop door.',
  ),
  'city-coffee-sidewalk': PoseCopy(
    name: 'Sidewalk coffee',
    body: PoseBodyCopy(
      head: 'Look off to the side as if something just came to mind.',
      shoulders: 'Let the shoulders swing loosely with each step.',
      hands: 'Hold the cup at waist level, other hand brushing back your hair.',
      waist: 'Stand tall with a slight lean forward.',
      legs: 'Walk toward the camera and catch the heel strike.',
    ),
    camera: 'Tripod about 100 cm high, 3–4 m away on the sidewalk. Burst while you walk.',
    framing: 'Full body, slightly left of center, pavement lines as guides.',
    safety: 'Stay on the sidewalk, close the lid tightly, and watch for people ahead.',
  ),
  'city-mural-foot': PoseCopy(
    name: 'Mural lean',
    body: PoseBodyCopy(
      head: 'Look down first, then lift your eyes to the camera.',
      shoulders: 'Keep both shoulders level and relaxed.',
      hands: 'Both hands in the jacket pockets, elbows back.',
      waist: 'Back on the wall, waist a little off it.',
      legs: 'One leg straight, the other foot flat on the wall, knee out.',
    ),
    camera: 'Tripod about 110 cm high, 3 m away, level to the wall. Timer, then burst.',
    framing: 'Full body, color blocks on both sides, whole shoe in frame.',
    safety: 'Check the wall can be used, keep soles clean, avoid wet paint.',
  ),
  'city-bus-stop': PoseCopy(
    name: 'Bus stop wait',
    body: PoseBodyCopy(
      head: 'Profile toward the street corner, chin slightly up.',
      shoulders: 'Lift the strap-side shoulder a little, relax the other.',
      hands: 'One hand on the backpack strap, the other raised to check your watch.',
      waist: 'Stand tall and turn the torso toward the corner.',
      legs: 'Feet hip-width apart, weight on the back foot.',
    ),
    camera: 'Tripod about 100 cm high, 3 m away, angled at the shelter. Timer plus burst.',
    framing: 'Full body, left third, shelter frame as a guide, space ahead.',
    safety: 'Stay in the waiting area, away from the curb, and pause when a bus arrives.',
  ),
  'city-rooftop-wind': PoseCopy(
    name: 'Rooftop breeze',
    body: PoseBodyCopy(
      head: 'Face the skyline and squint slightly into the breeze.',
      shoulders: 'Open the shoulders back, don’t hunch.',
      hands: 'One hand holds down your hair, the other on the railing.',
      waist: 'Stand tall with a slight turn, keeping the line clean.',
      legs: 'Out of frame, but keep your weight steady on both feet.',
    ),
    camera: 'Tripod about 130 cm high, 2 m away, slightly upward. Burst when the wind blows.',
    framing: 'Half body, left third, skyline on the right, horizon in the lower third.',
    safety: 'Stay inside the railing, weigh the tripod down, strap your phone.',
  ),
  'city-neon-glance': PoseCopy(
    name: 'Neon profile',
    body: PoseBodyCopy(
      head: 'Look back over your shoulder with a hint of mystery.',
      shoulders: 'Pull the near shoulder back to show the neck line.',
      hands: 'One hand on the small bag strap, the other relaxed.',
      waist: 'Twist the upper body toward the camera, hips to the side.',
      legs: 'One foot ahead, back toe touching down, weight in front.',
    ),
    camera: 'Tripod about 120 cm high, 2 m away. Use night mode and a 10-second timer.',
    framing:
        'Half body, right third, neon sign on the left, don’t block its text.',
    safety: 'Stay in a lit, busy spot, keep clear of the walkway, and watch wet ground.',
  ),
  'city-curb-step': PoseCopy(
    name: 'Curb step-up',
    body: PoseBodyCopy(
      head: 'Look down at your stepping foot, hair falling naturally.',
      shoulders: 'Relax, with a slight forward lean and no rounding.',
      hands: 'Hold the handbag in both hands in front of you.',
      waist: 'Stand tall and let your weight follow the stepping foot.',
      legs: 'One foot on the curb, one on the road, knees slightly bent.',
    ),
    camera: 'Tripod about 70 cm high, 3 m to the side, tilted slightly down. Use burst.',
    framing: 'Full body, curb line in the lower third as a guide.',
    safety: 'Choose a quiet street with no traffic, and wear lower heels if needed.',
  ),
  'city-phone-call': PoseCopy(
    name: 'Street phone call',
    body: PoseBodyCopy(
      head: 'Look down the street and laugh with your eyes.',
      shoulders: 'Keep the phone elbow in so the shoulder stays low.',
      hands: 'Phone at your ear, sunglasses held at waist level.',
      waist: 'Turn the torso slightly toward the street.',
      legs: 'Out of frame, but keep your weight on one leg.',
    ),
    camera: 'Tripod about 130 cm high, 1.5–2 m away, level. Use burst for the laugh.',
    framing: 'Half body, right third, blazer shoulders complete, street on the left.',
    safety: 'Just pose, don’t really talk on the phone near traffic, and stay curbside.',
  ),
  'city-alley-back': PoseCopy(
    name: 'Alley from behind',
    body: PoseBodyCopy(
      head: 'Back to the camera, head turned just enough to show your cheek.',
      shoulders: 'Keep both shoulders level and relaxed.',
      hands: 'Tote in one hand, the other trailing a fingertip along the wall.',
      waist: 'Stand tall with a gentle twist as you walk.',
      legs: 'Take small, steady steps and catch the skirt as a foot lifts.',
    ),
    camera: 'Tripod about 100 cm high at the alley mouth, 3–4 m away. Burst while you walk away.',
    framing: 'Full body, low center, alley walls converging as guide lines.',
    safety:
        'Choose a lit, busy alley and watch puddles, drains and motorbikes.',
  ),
  'city-beret-corner': PoseCopy(
    name: 'Beret on the corner',
    body: PoseBodyCopy(
      head: 'Look straight at the camera and tilt toward the hat side.',
      shoulders: 'Keep the raised-arm shoulder relaxed.',
      hands: 'One hand on the beret brim, the other pinching the coat collar.',
      waist: 'Turn slightly so the coat shoulder and collar show.',
      legs: 'Out of frame, but stand shoulder-width apart.',
    ),
    camera: 'Tripod about 140 cm high, 1.5–2 m away, slightly up. Timer plus burst.',
    framing: 'Half body, building edge on a third line, space above the hat.',
    safety: 'Stand under an arcade or well back from the crossing, and don’t chase the hat.',
  ),
  'city-bench-book': PoseCopy(
    name: 'Bench reading',
    body: PoseBodyCopy(
      head: 'Look down at the page with a soft, easy mouth.',
      shoulders: 'Let the shoulders drop, elbow resting lightly on the knee.',
      hands: 'One hand supports your cheek, the other holds the book.',
      waist: 'Relax forward without collapsing the back.',
      legs: 'Cross one leg over the other, ankle loose.',
    ),
    camera: 'Tripod about 80 cm high, 3 m away, level. A 10-second timer is enough.',
    framing:
        'Full body, left of center, bench and crossed legs fully in frame.',
    safety:
        'Check the bench is clean and sturdy, and give it up if someone waits.',
  ),
  'city-coat-spin': PoseCopy(
    name: 'Coat twirl',
    body: PoseBodyCopy(
      head: 'Whip your head around first and smile at the camera.',
      shoulders: 'Turn with the body, loose and open.',
      hands: 'Arms slightly out, about 30 cm from your sides.',
      waist: 'Keep the core tall as the axis of the turn.',
      legs: 'Small steps on your toes, half a turn is enough.',
    ),
    camera: 'Tripod about 90 cm high, 3.5 m away. Burst, and repeat five or six spins.',
    framing: 'Full body, centered, with room on both sides for the coat hem.',
    safety: 'Check the ground is flat and dry, and watch for passers-by.',
  ),
  'city-overpass-rail': PoseCopy(
    name: 'Overpass railing',
    body: PoseBodyCopy(
      head: 'Look back at the camera with a cool, lifted chin.',
      shoulders: 'Drop the shoulders, near one slightly back.',
      hands: 'Forearms on the rail, fingers loosely crossed.',
      waist: 'Lean in slightly, back straight.',
      legs: 'Feet shoulder-width apart, one slightly back.',
    ),
    camera:
        'Tripod about 100 cm high, 3 m inside the rail. Use burst as you turn.',
    framing: 'Full body, left third, traffic and rail lines behind, sky above.',
    safety:
        'Keep everything inside the rail and the tripod out of the walkway.',
  ),
  'city-flower-stall': PoseCopy(
    name: 'Flower stall crouch',
    body: PoseBodyCopy(
      head: 'Close your eyes to smell the bunch, then look up and smile.',
      shoulders: 'Keep the shoulders relaxed and forward.',
      hands: 'One hand lifts the flowers to your nose, the other on your knee.',
      waist: 'Crouch low without rounding the back.',
      legs: 'Feet hip-width, knees out, dress hem tucked in front.',
    ),
    camera:
        'Tripod about 70 cm high, 2.5 m away, slightly up. Burst the sniff.',
    framing: 'Full body, centered, flower buckets in front, shoes included.',
    safety: 'Rise slowly, watch wet ground, and don’t block the stall.',
  ),
  'city-bags-shoulder': PoseCopy(
    name: 'Shopping bag stop',
    body: PoseBodyCopy(
      head: 'Chin slightly up, with a satisfied look at the camera.',
      shoulders: 'Let shoulders fall back without being pulled crooked.',
      hands: 'Hook the bag handles with your fingers behind the shoulders.',
      waist: 'Stand tall with a slight lean back.',
      legs: 'Weight on one leg, the other toe lightly down.',
    ),
    camera:
        'Tripod about 100 cm high, 3 m away, level. Pose first, then burst.',
    framing: 'Full body, left of center in the doorway, bag logos visible.',
    safety: 'Stand beside the entrance and keep the bags light.',
  ),
  'city-subway-exit': PoseCopy(
    name: 'Subway exit',
    body: PoseBodyCopy(
      head: 'Look up mid-climb and smile as if you saw a friend.',
      shoulders: 'Keep them loose even with the phone in hand.',
      hands: 'One hand on the handrail, the other holds the phone low.',
      waist: 'Stand tall, torso turned slightly to the camera.',
      legs: 'One foot on a step, the other a step below, calm pace.',
    ),
    camera:
        'Tripod about 90 cm high on the landing, 4 m away, tilted down. Burst.',
    framing:
        'Full body, right third, the stair diagonal and handrail as guides.',
    safety:
        'Shoot off-peak, hold the railing, and don’t look down at the screen.',
  ),
  'city-night-bokeh': PoseCopy(
    name: 'Night cheek frame',
    body: PoseBodyCopy(
      head: 'Look right into the camera and tilt your head with a big smile.',
      shoulders: 'Keep the shoulders down as the hands go up.',
      hands: 'Cup your cheeks with fingertips under the ears.',
      waist: 'Stand tall and lean a little toward the camera.',
      legs: 'Out of frame, weight on the front foot.',
    ),
    camera: 'Tripod about 130 cm high, 1.5 m away. Use portrait mode and focus on the face.',
    framing: 'Half body, centered, street-light bokeh behind you.',
    safety:
        'Pick a lit street with people around, and don’t back toward the road.',
  ),
  'city-guardrail-phone': PoseCopy(
    name: 'Guardrail phone check',
    body: PoseBodyCopy(
      head: 'Look down at the screen with a faint smile.',
      shoulders: 'Keep the shoulders loose, not hunched.',
      hands: 'Phone at chest height, the other hand in a pocket.',
      waist: 'Rest the waist on the rail with a slight curve.',
      legs: 'Cross the ankles, the near foot in front.',
    ),
    camera: 'Tripod about 100 cm high, 3 m across the sidewalk, level. Timer, then burst.',
    framing: 'Full body, right third, with the rail line crossing the frame.',
    safety: 'Use the inner-side rail and shake it first to check it’s firm.',
  ),
  'city-jacket-shoulder': PoseCopy(
    name: 'Jacket over shoulder',
    body: PoseBodyCopy(
      head: 'Look straight at the camera with a calm, confident gaze.',
      shoulders: 'Keep the jacket shoulder steady, both sides level.',
      hands: 'Hook the jacket with one finger, other hand in a pocket.',
      waist: 'Stand tall and lean back slightly.',
      legs: 'One leg straight, the other forward, weight on the back leg.',
    ),
    camera: 'Tripod about 110 cm high, 3–3.5 m away, slightly up. Timer plus burst.',
    framing: 'Full body, left third, glass tower lines behind, space above the head.',
    safety:
        'Watch for glare in your eyes and don’t block the building entrance.',
  ),
  'city-steps-recline': PoseCopy(
    name: 'Steps recline',
    body: PoseBodyCopy(
      head: 'Lift your chin and lean the head back with a relaxed smile.',
      shoulders: 'Let the supporting shoulder sink, not shrug.',
      hands: 'Elbows back on the step above, palms flat.',
      waist: 'Lean back in one diagonal line without slumping.',
      legs: 'Legs stretched out, one crossed over the other.',
    ),
    camera: 'Tripod about 70 cm high, 3 m below the steps, slightly up. Timer plus burst.',
    framing: 'Full body, centered, step diagonal rising left to right.',
    safety: 'Pick dry, quiet steps, avoid loose stones, and keep your legs out of the way.',
  ),
  'city-watch-check': PoseCopy(
    name: 'Watch check',
    body: PoseBodyCopy(
      head: 'Look at the watch, pause a second, then look at the camera.',
      shoulders: 'Keep the raised-arm shoulder from creeping up.',
      hands: 'One wrist raised to your chest, the other hand relaxed.',
      waist: 'Stand tall with a slight turn, collar tidy.',
      legs: 'Out of frame, weight settled on one leg.',
    ),
    camera:
        'Tripod about 140 cm high, 1.5–2 m away, level. Burst the wrist lift.',
    framing: 'Half body, right of center, watch near a third intersection.',
    safety: 'Stay on the inner sidewalk and put valuables away right after.',
  ),
  'city-alley-crouch': PoseCopy(
    name: 'Alley crouch',
    body: PoseBodyCopy(
      head: 'Look up from under your brows with a cool look.',
      shoulders: 'Relax them forward, elbows on the knees.',
      hands: 'Fingers interlaced in front of the knees.',
      waist: 'Lean forward with a natural curve in the back.',
      legs: 'Crouch low, feet shoulder-width apart, knees slightly out.',
    ),
    camera: 'Tripod about 60 cm high, 2.5 m away, tilted up. Timer plus burst.',
    framing: 'Full body, left third, alley walls and pipes leading back.',
    safety: 'Stand up between rounds, and avoid broken glass and busy motorbike alleys.',
  ),
  'city-cap-down': PoseCopy(
    name: 'Cap pulled down',
    body: PoseBodyCopy(
      head: 'Tilt your head down so only the lower face shows.',
      shoulders: 'Keep the shoulders low and the pressing elbow down.',
      hands: 'Pinch the cap brim, the other hand in a pocket or at your side.',
      waist: 'Stand tall, torso slightly turned to the camera.',
      legs: 'Out of frame, but stand firmly on one leg.',
    ),
    camera: 'Tripod about 130 cm high, 1.5–2 m away, slightly up. Timer then burst.',
    framing: 'Half body, right third, jaw line clear, street behind you.',
    safety: 'Stand still while the brim blocks your view, and keep to the inner sidewalk.',
  ),
  'city-old-sign': PoseCopy(
    name: 'Under the old sign',
    body: PoseBodyCopy(
      head: 'Look off down the street with a wistful look.',
      shoulders: 'Rest the near shoulder lightly on the post.',
      hands: 'Both hands in your pockets, elbows loose.',
      waist: 'Lean the side of your waist on the post, not fully.',
      legs: 'Feet hip-width, outer foot slightly ahead.',
    ),
    camera: 'Tripod about 100 cm high, across the street or 3.5 m away. Shoot from the front-side.',
    framing: 'Full body, lower left, the sign in the upper third.',
    safety: 'Stay beside the door, check the post for wet paint, watch for falling items.',
  ),
  'city-rooftop-sit': PoseCopy(
    name: 'Rooftop sit',
    body: PoseBodyCopy(
      head: 'Gaze at the skyline with a calm face.',
      shoulders: 'Relax them back, supporting arm steady.',
      hands: 'One elbow on the raised knee, the other hand on the deck.',
      waist: 'Sit tall and lean back slightly.',
      legs: 'One knee bent, the other leg stretched out.',
    ),
    camera: 'Tripod about 70 cm high, 3–4 m away, level. Shoot at dusk, with a timer.',
    framing: 'Full body, left third, skyline on the right, horizon in the upper third.',
    safety: 'Sit well away from the edge, weigh the tripod down, and stop in strong wind.',
  ),
  'city-night-walk': PoseCopy(
    name: 'Night street stroll',
    body: PoseBodyCopy(
      head: 'Look at the neon on the side, relaxed and a bit mysterious.',
      shoulders: 'Keep them loose under the draped jacket.',
      hands:
          'One hand in a pocket, the other holds the jacket over the shoulder.',
      waist: 'Stand tall with a small turn.',
      legs: 'Walk slowly and catch the step so the coat swings.',
    ),
    camera: 'Tripod about 100 cm high, 4 m away. Walk at half speed and burst.',
    framing: 'Full body, a bit left, neon glow at both sides, room ahead.',
    safety: 'Stay on the sidewalk and in busy streets, away from the road.',
  ),
  'city-newsstand': PoseCopy(
    name: 'Newsstand reading',
    body: PoseBodyCopy(
      head: 'Peek over the top of the paper with a raised brow.',
      shoulders: 'Keep them low while you hold the paper up.',
      hands: 'Hold both sides of the paper between chest and nose.',
      waist: 'Stand tall and lean in slightly, as if absorbed.',
      legs: 'Feet shoulder-width apart, one slightly forward.',
    ),
    camera: 'Tripod about 120 cm high, 2.5–3 m away, level. Timer plus burst.',
    framing: 'Full body, centered, stand signs on both sides, feet in frame.',
    safety: 'Stand beside the stand, watch your step, and buy a paper after.',
  ),
  'city-platform-wait': PoseCopy(
    name: 'Platform waiting',
    body: PoseBodyCopy(
      head: 'Profile toward the oncoming train, looking far away.',
      shoulders: 'Relax them, with the coffee-side elbow loose.',
      hands: 'Coffee at chest height, the other hand in a pocket.',
      waist: 'Stand tall and side-on, coat falling naturally.',
      legs: 'Feet behind the yellow line, one slightly forward.',
    ),
    camera: 'Tripod about 100 cm high, 3 m back from the edge, if allowed. Burst a few frames.',
    framing: 'Full body, right third, yellow line as a guide, space toward the train.',
    safety: 'Stay behind the yellow line, stop shooting when a train arrives.',
  ),
  'city-street-jump': PoseCopy(
    name: 'Street jump',
    body: PoseBodyCopy(
      head: 'Look at the camera and laugh as big as you can.',
      shoulders: 'Lift them loosely so the body follows.',
      hands: 'Hold the jacket hem and pull it out like wings.',
      waist: 'Tighten the core, no bending in mid-air.',
      legs: 'Jump straight up, one knee tucked, land with bent knees.',
    ),
    camera: 'Tripod about 80 cm high, 4 m away, slightly up. Burst, and jump five to eight times.',
    framing: 'Full body, centered, extra space above for the height.',
    safety: 'Warm up, check the ground is flat, and stop if your knees hurt.',
  ),
  'city-tie-adjust': PoseCopy(
    name: 'Tie adjust',
    body: PoseBodyCopy(
      head: 'Chin slightly up with a confident smile at the camera.',
      shoulders: 'Keep them open and low as the hands rise.',
      hands: 'Pinch both sides of the knot and nudge it up.',
      waist: 'Stand tall with the chest open.',
      legs: 'Out of frame, weight even on both feet.',
    ),
    camera: 'Tripod about 140 cm high, close at about 1.5 m, facing you. Timer plus burst.',
    framing: 'Half body, centered, glass grid behind, knot near a third point.',
    safety: 'Watch reflections and security, and don’t block the entrance.',
  ),
  'city-planter-sit': PoseCopy(
    name: 'Planter edge sit',
    body: PoseBodyCopy(
      head: 'Laugh at the camera with a slight head tilt.',
      shoulders: 'Relax them forward, not hunched by the can.',
      hands: 'Forearms on knees, soda can hanging between them.',
      waist: 'Lean forward with a loose, curved back.',
      legs: 'Knees apart on the planter edge, feet flat.',
    ),
    camera: 'Tripod about 80 cm high, 3 m in front, level. Timer plus burst, can label forward.',
    framing: 'Full body, left third, plants beside you, shoes included.',
    safety: 'Wipe off the wet or dirty edge, don’t crush plants, take your can away.',
  ),
  'city-hood-up': PoseCopy(
    name: 'Hood up',
    body: PoseBodyCopy(
      head: 'Look up at the camera with a cool, calm face.',
      shoulders: 'Relax them, elbows not pinching in.',
      hands: 'Grab both sides of the hood and pull it over your head.',
      waist: 'Stand tall and lean back slightly.',
      legs: 'Out of frame, weight centered.',
    ),
    camera: 'Tripod about 130 cm high, 1.5–2 m away, slightly up. Burst the hood pull.',
    framing: 'Half body, right third, graffiti color on the left, hood shadow against the wall.',
    safety:
        'Check you can shoot here, stay still while the hood blocks your view.',
  ),
  'city-sneaker-tie': PoseCopy(
    name: 'Stair shoe tie',
    body: PoseBodyCopy(
      head: 'Look at the laces, then suddenly turn to the camera with a grin.',
      shoulders: 'Relax them forward, near shoulder leaning in.',
      hands: 'Both hands pull and knot the laces for real.',
      waist: 'Bend forward with a flat back.',
      legs: 'One foot on the step, knee bent, the other firm on the ground.',
    ),
    camera: 'Tripod about 80 cm high, 3 m from the side. Burst the head turn.',
    framing: 'Full body, left third, step lines as guides, sneakers clear.',
    safety:
        'Pick dry steps, keep one hand on the wall, don’t block passers-by.',
  ),
  'city-taxi-wave': PoseCopy(
    name: 'Hailing a cab',
    body: PoseBodyCopy(
      head: 'Look toward the traffic lane, focused like you’re really waiting.',
      shoulders: 'Press the raised-arm shoulder down.',
      hands: 'One hand raised and open, the other holds a briefcase.',
      waist: 'Stand tall, leaning slightly toward the road.',
      legs: 'Feet shoulder-width apart, curbside foot slightly forward.',
    ),
    camera: 'Tripod about 100 cm high, 4 m away, level. Burst at the top of each wave.',
    framing:
        'Full body, left third, road space on the right, hand not cropped.',
    safety:
        'Stay on the sidewalk, don’t actually stop a taxi, and watch the curb.',
  ),
  'city-glass-reflection': PoseCopy(
    name: 'Glass reflection',
    body: PoseBodyCopy(
      head: 'Look at your reflection’s eyes with a focused face.',
      shoulders: 'Relax them, near one slightly forward.',
      hands: 'One hand brushes your hair back, the other hangs loose.',
      waist: 'Stand tall, side-on to the glass, a step away.',
      legs: 'Out of frame, feet planted one step from the glass.',
    ),
    camera: 'Tripod about 130 cm high, 2 m away, angled to keep itself out. Timer plus burst.',
    framing: 'Half body, you and the reflection each take half the frame.',
    safety: 'Don’t bump the glass, step aside for doors, and skip shops that say no.',
  ),
  'city-duo-street-hold': PoseCopy(
    name: 'Strolling hand in hand',
    body: PoseBodyCopy(
      head: 'Both turn their heads toward the camera and smile.',
      shoulders:
          'Keep the inner shoulders relaxed and let the outer ones swing.',
      hands: 'Hold the inner hands; the left person carries a jacket, the right person has a hand in a pocket.',
      waist: 'Stand tall and stay steady while walking.',
      legs: 'Walk in step with slow strides on flat paving.',
    ),
    camera: 'Tripod about 110 cm, 5 m away; 10-second timer, walk in without stopping.',
    framing:
        'Full body of both on the right third, with no pole behind the heads.',
    safety:
        'Shoot in a pedestrian-only street and keep the tripod out of the way.',
  ),
  'city-duo-graffiti-lean': PoseCopy(
    name: 'Side by side at the graffiti wall',
    body: PoseBodyCopy(
      head: 'The left person looks at the camera with a slight chin lift; the right person looks far away.',
      shoulders: 'Shoulders rest on the wall with the inner ones touching.',
      hands: 'Cross arms over the chest, fingers relaxed.',
      waist:
          'Back lightly on the wall without slumping, leaning slightly inward.',
      legs: 'The left person bends one foot against the wall; the right person crosses the feet.',
    ),
    camera: 'Tripod about 100 cm, 4 m away; 10-second timer plus burst.',
    framing: 'Full body of both and the graffiti, on the left third.',
    safety:
        'Check the wall is clean and dry, keep the tripod out of foot traffic.',
  ),
  'city-duo-drink-cheers': PoseCopy(
    name: 'Street-corner drink cheers',
    body: PoseBodyCopy(
      head: 'Heads close, both smiling at the camera.',
      shoulders: 'Inner shoulders touch; the outer ones stay low.',
      hands: 'Each holds a drink in the near hand to clink and rests the other on the friend\'s arm.',
      waist: 'Lean slightly toward the middle with a straight back.',
      legs: 'Stagger your feet with weight on the back foot.',
    ),
    camera:
        'Tripod about 120 cm, 2.5 m away; timer plus burst, catch the clink.',
    framing:
        'Waist-up with cups and hands complete, centred against shop lights.',
    safety: 'Seal the lids, clink gently, and keep out of pedestrians\' way.',
  ),
  'city-duo-bench-earbuds': PoseCopy(
    name: 'Sharing earbuds on a bench',
    body: PoseBodyCopy(
      head: 'Heads close, both looking down at the phone and smiling.',
      shoulders: 'Shoulders rest together; do not hunch to get closer.',
      hands: 'One holds the phone while the other holds an earbud; free hands rest on the knees.',
      waist: 'Relax back against the bench and lean slightly inward.',
      legs: 'One keeps both feet down, the other crosses legs.',
    ),
    camera: 'Tripod about 100 cm, 4 m away, landscape; sit first, then start the timer.',
    framing: 'Full body of both with the bench and ground in frame, on the right third.',
    safety: 'Pick a stable bench away from traffic and keep the cable clear of the tripod.',
  ),
  'city-duo-mom-shop': PoseCopy(
    name: 'Mother and daughter window shopping',
    body: PoseBodyCopy(
      head: 'Heads close, both looking at the window; the mother talks and smiles.',
      shoulders: 'Relax the inner shoulders and do not stand stiffly.',
      hands: 'The mother links the daughter\'s arm and points at the window; the daughter carries a shopping bag.',
      waist: 'Stand tall and lean slightly toward each other.',
      legs: 'Match your pace with small steps on flat paving.',
    ),
    camera: 'Tripod about 100 cm, 4.5 m away; timer plus burst as you walk in slowly.',
    framing: 'Full body of both on the right third, window as background.',
    safety: 'Check the arcade floor for obstacles and keep the tripod out of the walkway.',
  ),
  'city-duo-hand-spin': PoseCopy(
    name: 'Hand-held twirl',
    body: PoseBodyCopy(
      head: 'The twirler turns the head to the camera and laughs; the partner watches them.',
      shoulders: 'The twirler raises an arm; the partner stays relaxed without pulling.',
      hands: 'The partner supports the raised hand while the twirler opens the other arm.',
      waist: 'The twirler tightens the core; the partner stays tall and leans slightly.',
      legs: 'The twirler turns on tiptoe; the partner stands steady.',
    ),
    camera: 'Tripod about 90 cm, 4 m away; timer with burst, repeat the twirl several times.',
    framing:
        'Full body of both with the swirling hem in frame, on the left third.',
    safety:
        'Choose flat non-slip ground, turn slowly and rest if you get dizzy.',
  ),
  'city-group-steps-pose': PoseCopy(
    name: 'Staggered on the street steps',
    body: PoseBodyCopy(
      head: 'Everyone looks at the camera with heads tilted different ways, no need to match.',
      shoulders:
          'Seated people lean forward; standing people lean on a wall or rail.',
      hands: 'The top person pockets both hands, the middle one rests a hand on a friend, the bottom one rests on knees.',
      waist: 'Stand or sit tall with a slight lean or turn.',
      legs: 'Stagger feet on different steps so none are hidden.',
    ),
    camera: 'Tripod about 100 cm, 5 m away, landscape; everyone settles before the timer.',
    framing: 'Full body of all with staggered heights so every face shows, group centred.',
    safety: 'Pick wide steps away from crossings and do not lean on loose railings.',
  ),
  'city-group-walk-toward': PoseCopy(
    name: 'Walking toward the camera',
    body: PoseBodyCopy(
      head: 'Everyone laughs with a friend; the middle person looks at the camera.',
      shoulders: 'Let the shoulders swing naturally as you walk.',
      hands: 'The end people swing arms; the middle person rests a hand on a friend and holds a drink.',
      waist: 'Stand tall and lean slightly inward so the line feels close.',
      legs:
          'Walk in step in a straight line without hiding each other\'s feet.',
    ),
    camera: 'Tripod about 80 cm, 8 m away, tilted slightly up, landscape; walk in from afar.',
    framing:
        'Full body of the whole line with perspective lines to the distance.',
    safety: 'Use a pedestrian-only street, walk slowly and keep an arm\'s distance.',
  ),
  'city-group-old-street-family': PoseCopy(
    name: 'Old street family portrait',
    body: PoseBodyCopy(
      head:
          'Everyone smiles at the camera with heads leaning toward the middle.',
      shoulders: 'Adult children lower the shoulder nearest the elder.',
      hands: 'The adult children on either side link the elder\'s arms; free hands hang or hold a small bag.',
      waist: 'Stand tall and lean slightly to the centre.',
      legs: 'Feet hip-width apart with the camera-side foot slightly forward.',
    ),
    camera:
        'Tripod about 100 cm, 5 m away, landscape; elders take position first.',
    framing: 'Full body of all centred with shop signs behind and no pole behind heads.',
    safety: 'Check the ground for the elders and shoot at quiet times.',
  ),
  'city-group-plaza-jump': PoseCopy(
    name: 'Street jump with peace signs',
    body: PoseBodyCopy(
      head: 'Everyone laughs at the camera with the chin level and eyes open.',
      shoulders: 'Let the shoulders carry the arms up without shrugging.',
      hands: 'Peace signs beside the face; the end people open their outer hand for balance.',
      waist: 'Sink the waist slightly, then stay tall mid-air.',
      legs: 'Jump together, toes relaxed, and land with soft knees.',
    ),
    camera: 'Tripod about 60 cm, 6 m away, tilted up, landscape; timer plus burst on a shared count.',
    framing: 'Full body with space above the heads and below the feet, group low-centre.',
    safety: 'Pick flat dry paving far from roads and keep an arm\'s distance when landing.',
  ),
};
