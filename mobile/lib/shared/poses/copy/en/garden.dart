import '../../pose_copy.dart';

/// 花園場景 36 個姿勢的英文文案（簡短版，繁體中文為正本）。
const poseCopyEnGarden = <String, PoseCopy>{
  'garden-flower-crown': PoseCopy(
    name: 'Put on the flower crown',
    body: PoseBodyCopy(
      head: 'Look up at the crown with your chin slightly raised.',
      shoulders: 'Keep your shoulders down even with your arms raised.',
      hands: 'Hold both sides of the crown and lower it with elbows out.',
      waist: 'Stand tall and lean back only a little.',
      legs: 'Feet shoulder-width apart, even if the legs are out of frame.',
    ),
    camera: 'Tripod at chest height (about 130 cm), 1.5 m away, portrait, 5 s timer with burst.',
    framing:
        'Half body with your face in the upper third and room above the crown.',
    safety: 'Check for bees on the flower wall and avoid thorny branches.',
  ),
  'garden-swing-sit': PoseCopy(
    name: 'Gentle swing',
    body: PoseBodyCopy(
      head: 'Tilt your head back, chin up, and laugh at the sky.',
      shoulders:
          'Open the chest and let your arms pull straight along the ropes.',
      hands: 'Wrap your fingers fully around both ropes at eye level.',
      waist: 'Lean back slightly and keep your core firm.',
      legs: 'Legs straight out front, together, toes pointed.',
    ),
    camera: 'Tripod about 80 cm high, 3 m away at an angle, tilted up a little, 10 s timer with burst.',
    framing: 'Full body with the ropes framing you and sky above; keep your toes in.',
    safety: 'Check the seat and ropes, swing gently, and keep the tripod outside the swing path.',
  ),
  'garden-arch-walk': PoseCopy(
    name: 'Under the rose arch',
    body: PoseBodyCopy(
      head: 'Look back toward the camera with a soft smile.',
      shoulders:
          'Keep the shoulders relaxed and turn only the head and upper body.',
      hands:
          'Touch a rose lightly with the near hand; the other hand hangs free.',
      waist: 'Walk forward and twist only the upper body.',
      legs: 'Take small steps and catch the mid-stride moment.',
    ),
    camera: 'Tripod about 100 cm high, 4 m away facing the arch centre, 10 s timer with burst.',
    framing: 'Full body inside the arch frame with the stone path as a leading line.',
    safety: 'Wet stones are slippery; touch only petals, not thorny stems.',
  ),
  'garden-grass-prone': PoseCopy(
    name: 'Lying on the grass',
    body: PoseBodyCopy(
      head: 'Face the camera with your chin in your palms and a sweet smile.',
      shoulders: 'Prop yourself on the elbows and keep the shoulders away from your ears.',
      hands: 'Rest your chin on your palms with fingers touching your cheeks.',
      waist: 'Lift the chest slightly and keep a gentle arch in your back.',
      legs: 'Kick your lower legs up and cross the ankles.',
    ),
    camera: 'Tripod at its lowest (about 30 cm), 2 m away, nearly level with the grass, 10 s timer with burst.',
    framing:
        'Full body in landscape, with blurred small flowers in the foreground.',
    safety: 'Check the lawn for ants, wet patches and sharp stones.',
  ),
  'garden-watering-can': PoseCopy(
    name: 'Watering the flowers',
    body: PoseBodyCopy(
      head: 'Look down at the flowers; the hat brim may shade your face.',
      shoulders: 'Relax the shoulders and do not hike up the lifting side.',
      hands: 'Hold the can by its handle and steady it with the other hand.',
      waist: 'Tilt forward slightly from the hips with a flat back.',
      legs: 'Stagger your feet, weight on the front foot.',
    ),
    camera: 'Tripod about 100 cm high, 3 m to the side, portrait, 10 s timer with burst.',
    framing: 'Full body with the water stream and flower bed on a third line.',
    safety: 'Fill the can only half full and keep your phone away from the splashes.',
  ),
  'garden-basket-carry': PoseCopy(
    name: 'Carrying a flower basket',
    body: PoseBodyCopy(
      head: 'Turn your face sideways and gaze softly at the flowers.',
      shoulders: 'Keep the shoulders level despite the weight of the basket.',
      hands:
          'Hook one arm through the handle and stroke a bloom with the other.',
      waist: 'Stand tall and do not let the basket pull you sideways.',
      legs: 'One foot slightly forward with the knees relaxed.',
    ),
    camera: 'Tripod about 110 cm high, 3 m away on the path, portrait, 10 s timer with burst.',
    framing:
        'Full body with the path as a leading line and you on a third line.',
    safety: 'Use flowers you brought and do not step backward while looking at the camera.',
  ),
  'garden-bench-side': PoseCopy(
    name: 'Sitting sideways on the bench',
    body: PoseBodyCopy(
      head: 'Turn your face to the camera with a gentle smile.',
      shoulders:
          'Keep the shoulders back and the backrest side slightly lower.',
      hands: 'Rest one hand on the backrest and hold a flower in the other.',
      waist: 'Sit on the front half of the seat, turned toward the lens.',
      legs: 'Knees together and angled to one side, skirt tidy.',
    ),
    camera:
        'Tripod about 90 cm high, 3 m away diagonally, 10 s timer with burst.',
    framing:
        'Full body with the wrought-iron curves as lines and space beside you.',
    safety:
        'Touch the iron seat first in case it is hot and keep the path clear.',
  ),
  'garden-petal-toss': PoseCopy(
    name: 'Tossing petals',
    body: PoseBodyCopy(
      head: 'Look up at the falling petals with a bright laugh.',
      shoulders: 'Keep your shoulders low while your arms swing up.',
      hands: 'Throw a handful of petals up and forward with open palms.',
      waist: 'Stay upright and lean back only a little.',
      legs: 'Feet shoulder-width apart with soft knees.',
    ),
    camera: 'Tripod at chest height (about 130 cm), 2 m away, tilted up, burst with a 10 s timer.',
    framing: 'Half body with extra space above you for the petals.',
    safety:
        'Use bought petals, never garden flowers, and pick them up afterwards.',
  ),
  'garden-sunflower-peek': PoseCopy(
    name: 'Sunflower peek',
    body: PoseBodyCopy(
      head: 'Tilt your head and show one eye with a playful look.',
      shoulders:
          'Raise the camera-side shoulder a little to hide behind the flower.',
      hands:
          'Hold the sunflower in front of half your face and steady the stem.',
      waist: 'Lean slightly forward as if playing hide-and-seek.',
      legs: 'Stand firm with weight on the back foot.',
    ),
    camera: 'Tripod about 130 cm high, 1.5 m away, level with your eyes, 5 s timer with burst.',
    framing: 'Half body with the flower in the upper middle and your eye on a third point.',
    safety: 'The stem is hairy and the flower is heavy, so switch hands often.',
  ),
  'garden-path-back': PoseCopy(
    name: 'Back view on the path',
    body: PoseBodyCopy(
      head: 'Turn your head slightly toward the flowers to show a bit of profile.',
      shoulders: 'Keep both shoulders level and relaxed.',
      hands: 'Clasp your hands loosely behind your back.',
      waist: 'Stand tall and let the cardigan hang straight.',
      legs: 'Walk at normal speed with small, steady steps.',
    ),
    camera: 'Tripod about 110 cm high, 4 m from where you start, lens along the path, 10 s timer with burst.',
    framing: 'Full body from behind with the path shrinking into the distance.',
    safety: 'Walk slowly on the stones and give way to other visitors.',
  ),
  'garden-tree-picnic': PoseCopy(
    name: 'Picnic in the shade',
    body: PoseBodyCopy(
      head: 'Look at the camera with your head slightly tilted.',
      shoulders: 'Relax the shoulders against the trunk.',
      hands: 'Hold an open book by your knee with a finger as the bookmark.',
      waist: 'Sit against the trunk without slouching.',
      legs: 'Knees bent and together, feet on the picnic blanket.',
    ),
    camera: 'Tripod about 70 cm high, 3 m away, tilted slightly down, 10 s timer with burst.',
    framing: 'Full body with the trunk on one side and dappled light on the blanket.',
    safety: 'Check for ants and dead branches before you sit down.',
  ),
  'garden-greenhouse': PoseCopy(
    name: 'Greenhouse window gaze',
    body: PoseBodyCopy(
      head: 'Look at the light outside the window with a relaxed face.',
      shoulders: 'Lower the near shoulder and lengthen your neck.',
      hands:
          'Touch a leaf lightly with one hand; the other hangs by your waist.',
      waist: 'Stand sideways with weight on the back foot.',
      legs: 'Keep your feet staggered even though they are out of frame.',
    ),
    camera: 'Tripod about 130 cm high, 2 m away, level, side-on to the window, 10 s timer with burst.',
    framing: 'Half body with the window light on your face and leaves in the foreground.',
    safety: 'The greenhouse is humid, so step out for air and do not tug the leaves.',
  ),
  'garden-fountain-edge': PoseCopy(
    name: 'Sitting by the fountain',
    body: PoseBodyCopy(
      head: 'Look down at the water and smile softly.',
      shoulders: 'Relax the shoulders and let the water side sink a little.',
      hands:
          'Skim the water lightly with the near hand and brace with the other.',
      waist: 'Turn slightly toward the water with a straight back.',
      legs: 'Feet together on the ground or one foot on the stone edge.',
    ),
    camera: 'Tripod about 90 cm high, 3 m away diagonally, level, 10 s timer with burst.',
    framing:
        'Full body with the water jet on one side and you on a third line.',
    safety: 'Check that the stone is dry and stable and read any signs about touching the water.',
  ),
  'garden-skirt-spread': PoseCopy(
    name: 'Kneeling and spreading the skirt',
    body: PoseBodyCopy(
      head: 'Look down at the spread skirt with a relaxed face.',
      shoulders: 'Keep the shoulders down and level, arms out to the sides.',
      hands: 'Pinch both sides of the hem and pull it out into a circle.',
      waist: 'Sit tall and lean forward slightly.',
      legs: 'Kneel on the grass with the skirt fanned all around.',
    ),
    camera: 'Tripod about 120 cm high, 3 m away, tilted down about 30 degrees, 10 s timer with burst.',
    framing: 'Full body with the skirt circle in the lower middle and your face on the top third.',
    safety: 'Check the lawn for glass and sprinklers and stand up one leg at a time.',
  ),
  'garden-parasol-walk': PoseCopy(
    name: 'Parasol stroll',
    body: PoseBodyCopy(
      head: 'Glance back toward the camera with a smiling chin tuck.',
      shoulders: 'Raise the parasol-side shoulder a little to keep it steady.',
      hands: 'Rest the parasol on your shoulder and lift the hem with the other hand.',
      waist: 'Twist the upper body slightly toward the lens.',
      legs: 'Walk slowly and catch the mid-stride moment.',
    ),
    camera: 'Tripod about 100 cm high, 4 m away among the flowers, level, 10 s timer with burst.',
    framing:
        'Full body with the parasol outline fully in the top of the frame.',
    safety: 'Hold the handle firmly in wind and lift the long hem to avoid tripping.',
  ),
  'garden-fence-chin': PoseCopy(
    name: 'Leaning on the white fence',
    body: PoseBodyCopy(
      head: 'Rest your chin on the back of your hand with a bright smile.',
      shoulders: 'Keep the shoulders relaxed and the fence side low.',
      hands: 'Stack your hands on the top rail and rest your chin on them.',
      waist: 'Lean in sideways without pressing against the rail.',
      legs: 'Cross your feet or stagger them, weight on the fence-side leg.',
    ),
    camera: 'Tripod about 110 cm high, 2.5 m away, level and slightly angled, 10 s timer with burst.',
    framing: 'Full body with the vertical pickets as background lines and you on a third.',
    safety: 'Check for splinters and do not put your full weight on the fence.',
  ),
  'garden-wisteria-reach': PoseCopy(
    name: 'Reaching for the wisteria',
    body: PoseBodyCopy(
      head: 'Look up at the blossoms with a natural smile.',
      shoulders: 'Stretch the reaching-side shoulder up and relax the other.',
      hands: 'Touch a hanging cluster with one hand and lift the skirt with the other.',
      waist: 'Lengthen upward and lean back slightly with a tight core.',
      legs: 'Rise onto your toes, feet close, knees soft.',
    ),
    camera: 'Tripod about 100 cm high, 3.5 m away, tilted up, 10 s timer with burst.',
    framing: 'Full body with the hanging blossoms as a natural frame.',
    safety:
        'Test your balance first and only touch the flowers, never pull them.',
  ),
  'garden-tea-pour': PoseCopy(
    name: 'Picnic tea pour',
    body: PoseBodyCopy(
      head: 'Look down at the cup with a relaxed smile.',
      shoulders: 'Keep your shoulders down and use only your arm to pour.',
      hands: 'Tilt the teapot toward the cup and steady the cup with the other hand.',
      waist: 'Sit tall and do not bend over.',
      legs: 'Sit cross-legged or sideways on the blanket.',
    ),
    camera: 'Tripod about 80 cm high, 2 m away, tilted slightly down, 10 s timer with burst.',
    framing: 'Half body with the teapot and cup in the lower middle and the basket at the edge.',
    safety: 'Use lukewarm water for the shoot and keep the cup steady on the blanket.',
  ),
  'garden-hedge-peek': PoseCopy(
    name: 'Hedge peek',
    body: PoseBodyCopy(
      head: 'Pop your head over the hedge with wide eyes and a cheeky grin.',
      shoulders: 'Keep the shoulders low behind the hedge and relaxed.',
      hands: 'Rest both hands on top of the hedge, fingers gripping the edge.',
      waist: 'Lean in against the hedge with a slight forward tilt.',
      legs: 'Stand firmly behind the hedge; a small stone can add height.',
    ),
    camera: 'Tripod about 140 cm high, 2 m away, level with the hedge top, 5 s timer with burst.',
    framing: 'Half body with the hedge top across the lower third and your face above it.',
    safety: 'Do not grab the stiff branches or climb the hedge, and check the ground behind it.',
  ),
  'garden-flower-offer': PoseCopy(
    name: 'Offering a bouquet',
    body: PoseBodyCopy(
      head: 'Dip your chin, then look up at the camera with a shy smile.',
      shoulders:
          'Relax the shoulders and push the offering side forward slightly.',
      hands: 'Hold the bouquet toward the lens and keep the other hand in a pocket.',
      waist: 'Stand tall and lean forward a little.',
      legs: 'Feet shoulder-width apart, weight steady.',
    ),
    camera: 'Tripod about 140 cm high, 1.5 m away, level at chest height, 5 s timer with burst.',
    framing: 'Half body with the bouquet softly blurred in the foreground.',
    safety: 'Keep the bouquet at least 30 cm from the lens and avoid sharp stems near the phone.',
  ),
  'garden-lawn-recline': PoseCopy(
    name: 'Reclining on the lawn',
    body: PoseBodyCopy(
      head: 'Tilt your head back, close your eyes and enjoy the sun.',
      shoulders: 'Drop the shoulders back and open the chest.',
      hands: 'Plant both hands behind you with the elbows slightly bent.',
      waist: 'Lean back about 30 degrees in one diagonal line.',
      legs: 'One leg straight out, the other knee bent with the foot flat.',
    ),
    camera: 'Tripod about 60 cm high, 3 m to the side, level, 10 s timer with burst.',
    framing: 'Full body on a third line with grass below and sky above.',
    safety: 'Avoid midday sun, use sunscreen and check the lawn for insects.',
  ),
  'garden-gazebo-pillar': PoseCopy(
    name: 'Leaning on the gazebo pillar',
    body: PoseBodyCopy(
      head: 'Look toward the garden with a calm face.',
      shoulders: 'Rest one shoulder on the pillar and keep the other low.',
      hands: 'Cross your arms loosely with hands near the elbows.',
      waist: 'Lean diagonally on the pillar and stand tall.',
      legs: 'One foot planted, the other crossed in front, toe tapping the ground.',
    ),
    camera:
        'Tripod about 110 cm high, 3.5 m away, level, 10 s timer with burst.',
    framing: 'Full body with the pillar as a vertical line and space where you look.',
    safety: 'Check for wet paint or dust, and keep your footing on slippery floors.',
  ),
  'garden-tree-read': PoseCopy(
    name: 'Reading under the tree',
    body: PoseBodyCopy(
      head: 'Look down at the page with a faint smile.',
      shoulders:
          'Let the shoulders rest against the trunk, neck slightly bent.',
      hands: 'Hold the book in both hands and turn a page.',
      waist: 'Sit tall against the trunk without sliding down.',
      legs: 'Cross one ankle over the other knee; canvas bag beside you.',
    ),
    camera: 'Tripod about 70 cm high, 3 m to the side, level, 10 s timer with burst.',
    framing: 'Full body with roots and the bag in front and you on a third.',
    safety: 'Check for ants and dead branches before sitting.',
  ),
  'garden-trowel': PoseCopy(
    name: 'Digging with a trowel',
    body: PoseBodyCopy(
      head: 'Look up at the camera with a happy grin under the hat.',
      shoulders: 'Relax the shoulders and let the digging arm hang naturally.',
      hands:
          'Push the trowel into the soil and rest the other hand on your knee.',
      waist: 'Keep a flat back while crouching.',
      legs: 'Crouch with feet slightly wider than shoulders, heels down.',
    ),
    camera: 'Tripod about 70 cm high, 2.5 m away, tilted slightly down, 10 s timer with burst.',
    framing: 'Full body with the flower bed and trowel in the lower part of the frame.',
    safety: 'Stand up now and then to avoid dizziness and never wave the sharp trowel.',
  ),
  'garden-bike-flowers': PoseCopy(
    name: 'Walking the flower bike',
    body: PoseBodyCopy(
      head: 'Look at the roadside flowers in profile with soft eyes.',
      shoulders: 'Relax the shoulders and keep the bike side from sinking.',
      hands: 'One hand on the handlebar, the other swinging or on the basket.',
      waist: 'Stand tall and lean slightly forward.',
      legs: 'Walk slowly at the pace of the wheels.',
    ),
    camera: 'Tripod about 100 cm high, 4 m ahead on the path, level, 10 s timer with burst.',
    framing:
        'Full body with the bike and flower basket filling half the frame.',
    safety:
        'Push, do not ride, give way to others and lift the bike over steps.',
  ),
  'garden-stepping-stones': PoseCopy(
    name: 'Stepping-stone hop',
    body: PoseBodyCopy(
      head: 'Look down at the next stone with a focused, happy smile.',
      shoulders: 'Let the shoulders swing loosely as you hop.',
      hands: 'Keep both hands slightly open at your sides for balance.',
      waist: 'Stand tall and lean forward a little.',
      legs:
          'One foot just leaving a stone, the other about to land on the ball.',
    ),
    camera: 'Tripod about 60 cm high, 4 m to the side, level, burst with a 10 s timer.',
    framing: 'Full body with the stones forming a diagonal leading line.',
    safety: 'Only hop on dry stones and walk if the gap is too wide.',
  ),
  'garden-koi-pond': PoseCopy(
    name: 'Feeding the koi',
    body: PoseBodyCopy(
      head: 'Look down at the fish with a calm, focused face.',
      shoulders: 'Relax the shoulders and tilt slightly toward the water.',
      hands: 'Reach one hand over the water and rest the other on your knee.',
      waist: 'Keep a flat back and tilt from the hips only.',
      legs: 'Crouch at the edge with weight toward the heels.',
    ),
    camera: 'Tripod about 70 cm high, 3 m to the side, level to slightly down, 10 s timer with burst.',
    framing:
        'Full body with the water in the lower half and rocks as foreground.',
    safety: 'The edge is mossy and slippery, so crouch steadily and use only approved fish food.',
  ),
  'garden-hat-tip': PoseCopy(
    name: 'Tipping the hat',
    body: PoseBodyCopy(
      head: 'Smile at the camera and give a small gentleman’s nod.',
      shoulders: 'Roll the shoulders back and open the chest.',
      hands: 'Hold the straw hat by the brim at chest level; the other hand hangs.',
      waist: 'Lean forward about 10 degrees as a greeting.',
      legs: 'Stand shoulder-width apart, weight in the middle.',
    ),
    camera:
        'Tripod about 140 cm high, 1.5 m away, level, 5 s timer with burst.',
    framing: 'Half body with the hat at your chest and your face in the upper third.',
    safety: 'Hold the brim firmly in wind and watch for loose straw.',
  ),
  'garden-arch-stand': PoseCopy(
    name: 'Standing in the arch',
    body: PoseBodyCopy(
      head: 'Face the camera with a level chin and a faint smile.',
      shoulders: 'Keep both shoulders level and do not hunch forward.',
      hands: 'Hands in pockets with the thumbs out.',
      waist: 'Stand tall, square to the camera, weight between your feet.',
      legs: 'Feet about shoulder-width apart, toes slightly out, centred under the arch.',
    ),
    camera: 'Tripod about 120 cm high, 4 m away, level with the arch centre, 10 s timer with burst.',
    framing: 'Full body, symmetrical, with the rose arch as a frame.',
    safety: 'Do not lean on the thorny arch or touch the stems.',
  ),
  'garden-picnic-recline': PoseCopy(
    name: 'Reclining on the picnic blanket',
    body: PoseBodyCopy(
      head: 'Look at the camera with your head resting on your hand.',
      shoulders: 'Relax the shoulders and keep the propped shoulder down.',
      hands: 'Prop your head on one hand and hold grapes in the other.',
      waist: 'Curve gently on your side without collapsing.',
      legs: 'Legs straight and crossed at the ankles.',
    ),
    camera: 'Tripod about 40 cm high, 3 m away, level, landscape, 10 s timer with burst.',
    framing:
        'Full body diagonally across the frame with food in the foreground.',
    safety: 'Check the blanket for stones and swap sides to avoid numb elbows.',
  ),
  'garden-coin-toss': PoseCopy(
    name: 'Fountain coin toss',
    body: PoseBodyCopy(
      head: 'Look back over your shoulder at the camera with a big smile.',
      shoulders:
          'Relax the shoulders and bring the tossing shoulder back a little.',
      hands:
          'Toss a coin behind you with one hand; the other hangs by your side.',
      waist: 'Twist slightly back while keeping your spine straight.',
      legs: 'Feet shoulder-width apart and away from the pool edge.',
    ),
    camera:
        'Tripod about 130 cm high, 2 m away, level, burst with a 10 s timer.',
    framing: 'Half body with the fountain spray and flowers behind you.',
    safety: 'Stay a step from the edge and toss only where coins are allowed.',
  ),
  'garden-walk-toward': PoseCopy(
    name: 'Walking toward the camera',
    body: PoseBodyCopy(
      head: 'Look at the flower beds at the side with a relaxed face.',
      shoulders: 'Let the shoulders sway gently with each step.',
      hands: 'Adjust one cuff with the other hand as you walk.',
      waist: 'Stand tall and lean forward a little.',
      legs: 'Walk naturally and catch the heel-strike moment.',
    ),
    camera: 'Tripod about 100 cm high, 5 m down the path, lens along the path, 10 s timer with burst.',
    framing: 'Full body down the path with flower beds on both sides.',
    safety: 'Watch the ground and slow down near the tripod.',
  ),
  'garden-sunflower-tall': PoseCopy(
    name: 'Standing beside tall sunflowers',
    body: PoseBodyCopy(
      head: 'Look up at the flower heads with an awed smile.',
      shoulders: 'Raise the shoulder on the flower side slightly.',
      hands: 'Steady a stem with one hand and put the other on your hip.',
      waist: 'Stand tall and lean back a little to lift your gaze.',
      legs: 'Feet shoulder-width apart, not on the roots.',
    ),
    camera: 'Tripod about 100 cm high, 4 m away, tilted up to catch the full row, 10 s timer with burst.',
    framing: 'Full body beside the row with sky above.',
    safety: 'Handle the stems gently and stay on the path in strong sun.',
  ),
  'garden-ivy-wall': PoseCopy(
    name: 'Standing by the ivy wall',
    body: PoseBodyCopy(
      head: 'Face the camera with a slight chin tuck and a steady gaze.',
      shoulders: 'Lean one shoulder on the wall and relax the other.',
      hands: 'Hands in pockets with the thumbs out.',
      waist: 'Stand sideways and tall, not pressed flat on the wall.',
      legs: 'Back foot near the wall, front toe lightly touching the ground.',
    ),
    camera: 'Tripod about 110 cm high, 3 m away, level and slightly angled, 10 s timer with burst.',
    framing: 'Full body on a third line with the ivy wall as background.',
    safety: 'Brush off insects, do not pull the vines, and lean lightly on old bricks.',
  ),
  'garden-phone-macro': PoseCopy(
    name: 'Phone macro of a flower',
    body: PoseBodyCopy(
      head: 'Look at the flower in profile with full focus.',
      shoulders: 'Keep the shoulders relaxed while bending.',
      hands: 'Hold the phone close to the bloom and steady the stem with the other hand.',
      waist: 'Hinge from the hips with a flat back.',
      legs: 'Feet staggered, knees soft, weight on the front foot.',
    ),
    camera: 'Tripod about 120 cm high, 1.5 m away, level with your profile, 5 s timer with burst.',
    framing:
        'Half body with a blurred flower in the foreground and you on a third.',
    safety: 'Beware of bees and spiders and do not step into the bed.',
  ),
  'garden-lawn-leap': PoseCopy(
    name: 'Lawn leap',
    body: PoseBodyCopy(
      head: 'Look straight ahead with a big laugh and a level head.',
      shoulders: 'Let the shoulders follow the arm swing.',
      hands: 'Swing your arms front and back as in a run.',
      waist: 'Lean forward a little and keep the core tight.',
      legs:
          'Split the legs front and back; land on the ball of the front foot.',
    ),
    camera: 'Tripod about 60 cm high, 5 m to the side, level, burst with a 10 s timer.',
    framing: 'Full body mid-frame with space above and in front for the jump.',
    safety: 'Warm up first, check the lawn for holes and land with bent knees.',
  ),
  'garden-duo-smell-flower': PoseCopy(
    name: 'Smelling a flower together',
    body: PoseBodyCopy(
      head: 'Heads near the same bloom, eyes closed or on it, then turn to each other.',
      shoulders: 'Inner shoulders touch lightly with the outer ones relaxed.',
      hands: 'The left person steadies the stem; the right person cups the petals; free hands behind or on knees.',
      waist: 'Hinge at the hips with a flat back.',
      legs: 'Feet hip-width apart with soft knees, outside the flowerbed.',
    ),
    camera:
        'Tripod about 90 cm, 3 m away, aimed slightly down; timer plus burst.',
    framing: 'Full body of both on the left third with the flowers in the lower third.',
    safety: 'Touch the flower gently, check for bees and keep out of the bed.',
  ),
  'garden-duo-friends-twirl': PoseCopy(
    name: 'Friends twirling on the lawn',
    body: PoseBodyCopy(
      head: 'Tilt the heads back slightly and laugh at the camera with eyes open.',
      shoulders: 'Relax the shoulders and let the outer ones swing out.',
      hands: 'Hold both hands and push out into a circle without pulling.',
      waist: 'Tighten the core and lean back slightly to balance each other.',
      legs: 'Take light small steps on the balls of the feet.',
    ),
    camera: 'Tripod about 90 cm, 4 m away; timer plus burst, repeat the twirl.',
    framing: 'Full body with the flying skirt in frame, on the left, flowers on the right.',
    safety: 'Choose flat grass free of holes, slow down and steady yourselves before letting go.',
  ),
  'garden-duo-bench-read': PoseCopy(
    name: 'Reading together on a bench',
    body: PoseBodyCopy(
      head: 'One rests the head on the other\'s shoulder; both look down at the book.',
      shoulders: 'The supporting shoulder lifts slightly; the other drops.',
      hands: 'The left person holds the book; the right person turns the page and hooks the other\'s arm.',
      waist: 'Lean lightly on the backrest, no hunching.',
      legs: 'One keeps feet flat, the other crosses legs.',
    ),
    camera: 'Tripod about 100 cm, 4 m away, landscape; sit first, then start the timer.',
    framing: 'Full body with the bench and ground, on the right third with the path on the left.',
    safety: 'Check that the bench is dry and stable and keep the book clear of faces.',
  ),
  'garden-duo-strawberry-feed': PoseCopy(
    name: 'Feeding strawberries',
    body: PoseBodyCopy(
      head: 'The feeder smiles at the partner who opens their mouth toward the berry.',
      shoulders: 'Shoulders relax with a slight lean in.',
      hands: 'The feeder offers the berry with a hand underneath; the other rests hands on knees.',
      waist: 'Sit tall and lean toward each other without crushing the food.',
      legs: 'Sit cross-legged or sideways with feet on the mat.',
    ),
    camera:
        'Tripod about 120 cm, 2 m away, aimed slightly down; timer plus burst.',
    framing: 'Waist-up with hands, berry and a corner of the basket in frame.',
    safety: 'Wash the berries, mind allergies, and weigh the mat corners down.',
  ),
  'garden-duo-father-daughter': PoseCopy(
    name: 'Father and daughter on the flower path',
    body: PoseBodyCopy(
      head: 'Both look back at the camera and smile, the daughter\'s head leaning toward her father.',
      shoulders:
          'Relax the shoulders; the daughter lowers the one near her father.',
      hands: 'The daughter links her father\'s arm; his other hand is in a pocket or holds hers.',
      waist: 'Stand tall and turn the upper body inward for the look-back.',
      legs: 'Walk in step with short slow strides on the path.',
    ),
    camera: 'Tripod about 100 cm, 4.5 m away; timer plus burst as you walk in and look back.',
    framing:
        'Full body of both on the left third with flowers framing the path.',
    safety: 'Wear non-slip shoes, walk slowly and keep out of the flowerbeds.',
  ),
  'garden-duo-crown-swap': PoseCopy(
    name: 'Crowning each other',
    body: PoseBodyCopy(
      head: 'Look at each other first, then turn to the camera, lowering the head to take the crown.',
      shoulders: 'Relax the shoulders; the raised side lifts naturally.',
      hands:
          'Each places a flower crown on the other\'s head at the same time.',
      waist: 'Stand tall and lean slightly toward each other.',
      legs: 'Face each other with feet firmly planted.',
    ),
    camera: 'Tripod about 120 cm, 2.5 m away; timer plus burst, crown first then look.',
    framing: 'Waist-up with crowns and hands complete, flowers softly behind.',
    safety: 'Place the crowns gently and tape exposed wire; check for pollen allergies.',
  ),
  'garden-group-lawn-star': PoseCopy(
    name: 'Lying in a flower shape',
    body: PoseBodyCopy(
      head: 'Heads toward the middle, faces to the camera with eyes open.',
      shoulders: 'Shoulders rest on the grass without lifting.',
      hands:
          'Fold hands under the head, elbows out and clear of friends\' faces.',
      waist: 'Lie flat with the body stretching outward.',
      legs: 'Legs straight or slightly bent with toes relaxed.',
    ),
    camera: 'Camera about 2 m high pointing down; timer plus burst on a stable perch.',
    framing:
        'Full body of all in a flower shape at the centre with grass around.',
    safety: 'Check the grass is dry and free of insects or stones, and rise one at a time.',
  ),
  'garden-group-arch-family': PoseCopy(
    name: 'Family under the flower arch',
    body: PoseBodyCopy(
      head: 'Everyone smiles at the camera; the seated elder is the most relaxed.',
      shoulders: 'Standing adults rest a hand on the elder\'s shoulder without shrugging.',
      hands: 'The elder folds hands in the lap; the adults at the sides rest one hand on the elder\'s shoulder.',
      waist:
          'The seated elder sits tall; the others lean in to form a triangle.',
      legs: 'The elder keeps feet together; the others stand hip-width and avoid stepping on hems.',
    ),
    camera: 'Tripod about 100 cm, 5 m away; the elder sits first, then start the timer.',
    framing: 'Full body of all framed by the arch, with its flowers on both sides in frame.',
    safety: 'Seat the elder on a sturdy chair and check the arch is secure before standing under it.',
  ),
  'garden-group-tea-party': PoseCopy(
    name: 'Garden tea party',
    body: PoseBodyCopy(
      head: 'The cake cutter looks at the cake, the pourer at the cup; others smile at one another, one or two at the camera.',
      shoulders: 'Relax the shoulders and lean slightly toward the table.',
      hands: 'The left person cuts cake, the middle person pours tea, the right two hold cups or plates.',
      waist: 'Sit or stand tall at staggered heights.',
      legs: 'Standing people plant their feet near the table; seated people tuck feet beside the chair legs.',
    ),
    camera: 'Tripod about 100 cm, 4.5 m away, landscape; keep actions natural.',
    framing:
        'Full body of all with cake, teapot and cups in frame, table centred.',
    safety: 'Handle knives and hot tea slowly and keep cups away from the table edge.',
  ),
  'garden-group-run-hands': PoseCopy(
    name: 'Running hand in hand',
    body: PoseBodyCopy(
      head: 'Everyone laughs at the camera with the head slightly raised and eyes open.',
      shoulders:
          'Relax the shoulders and let the line open up while holding hands.',
      hands: 'The end people open their outer hands; the others hold hands with bent arms.',
      waist: 'Lean slightly forward with a firm core and similar angles.',
      legs: 'Jog lightly on the front of the feet in step.',
    ),
    camera: 'Tripod about 60 cm, 8 m from the start, tilted up, burst on; run toward the camera after the timer.',
    framing:
        'Full body of the whole line, centred low with trees and sky above.',
    safety: 'Use flat grass without holes, let go of hands if unsteady, and stop two metres short of the tripod.',
  ),
};
