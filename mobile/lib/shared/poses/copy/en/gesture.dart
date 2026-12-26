import '../../pose_copy.dart';

/// 手勢場景 16 個姿勢的英文文案（簡短版，繁體中文為正本，issue #103）。
const poseCopyEnGesture = <String, PoseCopy>{
  'gesture-finger-heart': PoseCopy(
    name: 'Finger hearts',
    body: PoseBodyCopy(
      head: 'Lean heads toward each other and look at the top of the lens.',
      shoulders: 'Relax the shoulders and let the inner ones touch.',
      hands: 'Each person raises one hand beside the cheek and crosses thumb and index finger into a small heart facing the camera, both hearts at the same height.',
      waist: 'Stand tall and tilt slightly toward the middle.',
      legs: 'Feet shoulder-width apart with weight in the middle.',
    ),
    camera: 'Tripod about 120 cm, 2 m away. Check that no fingers or hair block the hearts, then use a 10-second timer.',
    framing: 'Waist-up with both hearts on the upper-third line, the pair on the left and space on the right.',
    safety: 'Keep fingers away from eyes and glasses. Relax the hands between shots.',
  ),
  'gesture-heart-overhead': PoseCopy(
    name: 'Big heart overhead',
    body: PoseBodyCopy(
      head:
          'Heads close but not glued, chin slightly down, eyes up to the lens.',
      shoulders: 'Inner shoulders touch lightly; keep the raised side relaxed.',
      hands: 'The left person raises the right hand and the right person the left; arms curve overhead and fingertips meet to form one big heart.',
      waist:
          'Stand tall and close together so both arms form a symmetrical arc.',
      legs:
          'Feet shoulder-width apart, inner feet slightly in, weight centred.',
    ),
    camera: 'Tripod about 110 cm, 2.5 m away; leave room above for the heart, then use a timer and burst.',
    framing: 'Waist-up with at least one head of space above for the complete heart, the pair centred.',
    safety: 'Lower your arms between shots, and check overhead for branches or lights.',
  ),
  'gesture-half-heart': PoseCopy(
    name: 'Two halves of a heart',
    body: PoseBodyCopy(
      head: 'Tilt heads toward the middle and look at the lens.',
      shoulders: 'Inner shoulders touch while the outer ones stay low.',
      hands: 'Each person curves thumb and index finger of the inner hand into half a heart and brings them together into one heart at chest height.',
      waist:
          'Stand tall and turn slightly inward so the heart faces the camera.',
      legs: 'Feet steady, inner foot close to the partner, weight on the inner side.',
    ),
    camera: 'Tripod about 120 cm, 2 m away; frame the heart first, then use a timer and burst.',
    framing: 'Waist-up with the heart slightly above centre and both arms in frame, the pair on the left third.',
    safety: 'Warn each other before turning so heads do not bump. Adjust the distance rather than squeezing.',
  ),
  'gesture-ok-hand': PoseCopy(
    name: 'OK hands',
    body: PoseBodyCopy(
      head: 'Faces toward the camera with the eyes showing through the finger rings and heads tilted the same way.',
      shoulders: 'Shoulders relaxed and close, the middle person half a step back so no face is blocked.',
      hands: 'Each person holds one hand in front of an eye making an OK ring toward the lens like round glasses, all three at the same height.',
      waist: 'Stand tall and lean slightly toward the middle.',
      legs: 'Feet shoulder-width apart with weight centred.',
    ),
    camera: 'Tripod about 130 cm, 2.5 m away, landscape; check that all three rings face the lens, then use a timer and burst.',
    framing: 'Waist-up with the group centred, eyes on the upper-third line and every ring in full view.',
    safety: 'Move slowly near the eyes. Glasses wearers should hold the ring outside the frame.',
  ),
  'gesture-peace': PoseCopy(
    name: 'Double peace',
    body: PoseBodyCopy(
      head: 'Squeeze faces together and laugh at the camera.',
      shoulders:
          'Relaxed shoulders close together; uneven heights look natural.',
      hands: 'Each person raises one hand in a V sign, palm to the camera, the three hands at high, middle and low heights without overlapping.',
      waist: 'Lean slightly toward the middle without rounding the back.',
      legs: 'Feet steady, the shortest person a little in front.',
    ),
    camera: 'Tripod about 120 cm, 2 m away, portrait; timer plus burst, and say the word at the moment of the shot.',
    framing: 'Waist-up with all three faces and V signs in frame and no hand covering a face.',
    safety: 'Mind hair and glasses when squeezing together, and watch your hands when moving.',
  ),
  'gesture-number-2026': PoseCopy(
    name: 'Number 2026',
    body: PoseBodyCopy(
      head: 'Smile at the camera; heights do not need to match.',
      shoulders: 'Relaxed shoulders, close together and roughly level.',
      hands: 'Left to right: the first shows 2, the second 0 (a circle), the third 2 and the fourth 6 (thumb and pinky), all at chest height with palms to the camera.',
      waist: 'Stand tall and face slightly toward the middle.',
      legs: 'Stand side by side with feet steady.',
    ),
    camera: 'Tripod about 130 cm, 3 m away, landscape; set the 2-0-2-6 order first, then timer and burst.',
    framing: 'Waist-up with the four hands on one horizontal line below centre, readable left to right.',
    safety: 'Drop the signs between shots, and rehearse the order so nobody is blocked.',
  ),
  'gesture-high-five': PoseCopy(
    name: 'Frozen high five',
    body: PoseBodyCopy(
      head: 'Turn heads to the camera; look at the lens, not at the hands.',
      shoulders: 'Stand slightly angled; the camera-side shoulder relaxes and the other leads the arm forward.',
      hands: 'Each person reaches out one arm and the palms meet at the centre of the frame with fingers spread; the other hand hangs or rests on the hip.',
      waist:
          'Stand tall and lean in slightly as if pausing just before the clap.',
      legs: 'Stagger the feet with the front foot toward your partner and weight on the back foot.',
    ),
    camera: 'Tripod about 120 cm, 2.5 m away, landscape; use burst and count to three before the clap.',
    framing: 'Waist-up with the touching palms at the centre and both arms in frame.',
    safety: 'Clap gently, and take off sharp rings and watches first.',
  ),
  'gesture-back-to-back': PoseCopy(
    name: 'Back to back',
    body: PoseBodyCopy(
      head: 'Lean heads back toward each other, turn faces to the camera and smile.',
      shoulders: 'Press shoulder blades together and share a little weight.',
      hands: 'Fold both arms across the chest, hands lightly gripping the upper arms with elbows tucked.',
      waist:
          'Stand tall with hips and backs touching, forming a steady A shape.',
      legs: 'Feet shoulder-width apart, toes forward, knees slightly bent.',
    ),
    camera: 'Tripod about 100 cm, 3.5 m away, tilted slightly up, portrait; use a 10-second timer and walk back.',
    framing: 'Full body with a little headroom and both pairs of feet in frame; the contact line sits at the centre.',
    safety: 'Do not let go or lean back suddenly, and the taller person should ease off the weight.',
  ),
  'gesture-crouch-stand': PoseCopy(
    name: 'Crouch and stand',
    body: PoseBodyCopy(
      head: 'Smile at the camera; the standing person in the middle is tallest with the crouchers lower on each side.',
      shoulders: 'The crouchers relax their shoulders and the standing person does not press down.',
      hands: 'The standing person rests a hand on each crouching person\'s shoulder lightly; the crouchers each flash a V and rest the other hand on a knee.',
      waist: 'The crouchers lean slightly forward; the standing person stands tall and leans in a little.',
      legs: 'The crouchers balance on the balls of their feet with knees out; the standing person stands shoulder-width apart behind them.',
    ),
    camera: 'Tripod about 90 cm, 3.5 m away, portrait; set the positions first, then timer and burst.',
    framing: 'Full body of all three with feet in frame, heads forming an inverted V, centred with a little ground below.',
    safety: 'Stretch your ankles before crouching, and stand up right after the shot. Rest hands lightly on shoulders.',
  ),
  'gesture-hands-stack': PoseCopy(
    name: 'Hands stacked cheer',
    body: PoseBodyCopy(
      head: 'Look up at the camera with heads toward the centre of the circle and chins off the chest.',
      shoulders:
          'Shoulders relaxed and leaning into the middle in a small triangle.',
      hands: 'The first person puts a palm down in the centre, the second stacks on top and the third last, backs of hands up; free hands rest on a friend\'s back.',
      waist: 'Lean slightly forward without bending so low that faces are blocked.',
      legs: 'Feet shoulder-width apart, toes toward the centre, weight even.',
    ),
    camera: 'Shoot from above: tripod or tall stool about 170 cm, 1.5 m from the circle, tilted down; set the timer and cheer.',
    framing: 'Waist-up with the stacked hands at the centre and three faces around them, all in frame.',
    safety: 'Stack gently so nobody\'s hand is pressed, and set the phone on a stable stool.',
  ),
  'gesture-point-each': PoseCopy(
    name: 'Pointing at each other',
    body: PoseBodyCopy(
      head: 'Smile big at the camera, heads tilting toward the person being pointed at.',
      shoulders:
          'Shoulders close, the pointing side reaching slightly forward.',
      hands: 'Each person points an index finger at the partner, stopping beside the cheek without touching, and rests the other hand on the hip; fingers stay off faces.',
      waist: 'Stand tall and turn slightly toward each other with the hip-hand elbow out.',
      legs: 'Feet shoulder-width apart with the inner foot slightly forward.',
    ),
    camera: 'Tripod about 120 cm, 2.5 m away, portrait; timer plus burst, since the point itself is the best moment.',
    framing: 'Waist-up with both fingers and arms in frame, the pair centred and no fingertip covering a face.',
    safety: 'Keep fingertips a fist away from the face, and steady yourself when you laugh.',
  ),
  'gesture-hand-frame': PoseCopy(
    name: 'Hand frames',
    body: PoseBodyCopy(
      head: 'Faces close with heads tilted inward, eyes on the lens and a natural look.',
      shoulders:
          'Shoulders close and relaxed; do not hike them when the hands go up.',
      hands: 'Each person makes a rectangle with both thumbs and index fingers around their own face, thumbs meeting under the chin and index fingers above the forehead, the two frames side by side.',
      waist: 'Stand tall and lean slightly together with both frames at the same height.',
      legs: 'Feet steady with weight in the middle.',
    ),
    camera: 'Tripod about 120 cm, 2 m away, portrait; line up both frames, then timer and burst.',
    framing: 'Waist-up with both frames and faces complete, the faces on the upper third.',
    safety: 'Keep hands off eyes and glasses, and relax between shots.',
  ),
  'gesture-jump-freeze': PoseCopy(
    name: 'Frozen jump',
    body: PoseBodyCopy(
      head: 'Everyone faces the camera mid-air laughing, chin down and not looking up.',
      shoulders:
          'Let the shoulders rise with the arms and relax before landing.',
      hands: 'Everyone throws both hands up with fingers spread and arms straight at similar heights.',
      waist: 'Stay tall like a vertical line, without leaning back.',
      legs: 'All feet leave the ground together with knees bent and toes pointed down at a similar height.',
    ),
    camera: 'Tripod about 60 cm, 4 m away, tilted slightly up, landscape; use high-speed burst and jump on three.',
    framing: 'Full body with feet still in frame at the peak, plenty of headroom, centred.',
    safety: 'Jump on flat non-slip ground, warm up first, bend the knees on landing and avoid colliding.',
  ),
  'gesture-sunglasses-stack': PoseCopy(
    name: 'Sunglasses stack',
    body: PoseBodyCopy(
      head: 'Everyone wears sunglasses and faces the camera with a cool look, three heads on a diagonal from tall to short without covering the lenses.',
      shoulders: 'Shoulders low and relaxed, the tallest at the back close to the front person\'s shoulder.',
      hands: 'The front person puts hands on hips or in pockets, the middle person rests a hand on the front person\'s shoulder and the back person on the middle person\'s.',
      waist: 'Stand tall and let the back two lean in so the heads line up diagonally.',
      legs: 'Feet steady, the back people stepping slightly forward.',
    ),
    camera: 'Tripod about 110 cm, 2.5 m away, portrait; set the diagonal, check all three pairs of sunglasses are visible, then timer and burst.',
    framing: 'Waist-up with the heads on a diagonal from lower left to upper right, centred and no lenses blocked.',
    safety: 'Watch your step with sunglasses on, and do not press on the front person\'s glasses.',
  ),
  'gesture-forced-perspective': PoseCopy(
    name: 'Forced perspective',
    body: PoseBodyCopy(
      head: 'The near person looks just above the palm and the far person looks at the camera, both smiling.',
      shoulders: 'The near person relaxes the shoulders when reaching out and the far person keeps them low.',
      hands: 'The near person stretches an open palm up toward the lens as if holding someone, while the far person stands about 6 m away and sits or leans so they appear on the palm.',
      waist: 'The near person turns slightly and the far person sits tall.',
      legs: 'The near person keeps feet steady with weight slightly back; the far person bends the knees like sitting on a palm.',
    ),
    camera: 'Fix the tripod at about 100 cm and use the 1x lens in portrait. Keep the near person about 1 m away and the far person about 6 m, and nudge the far person until aligned.',
    framing: 'Full body of both with the palm at the centre and the small far person on top of it, ground level.',
    safety: 'The far person stands somewhere flat and safe, never on a roadway or by water. Use hand signals instead of backing into danger.',
  ),
  'gesture-walk-away': PoseCopy(
    name: 'Walking past the lens',
    body: PoseBodyCopy(
      head: 'Heads turn in different directions, none to the camera, with relaxed faces.',
      shoulders:
          'Shoulders swing naturally with the stride, close but not touching.',
      hands: 'Hands move naturally, one in a pocket, one holding a coffee and one fixing the hair, not all doing the same thing.',
      waist: 'Stand tall with a slight forward lean led by the stride.',
      legs: 'Step off with the same foot at the same stride length along one line.',
    ),
    camera: 'Tripod about 100 cm, 5 m away, landscape; use burst while walking toward the camera and pick the most even stride.',
    framing: 'Full body with the three centred across about 80% of the width and space ahead of them.',
    safety: 'Pick a car-free path and watch where you walk, not only the pose.',
  ),
};
