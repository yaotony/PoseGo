import '../../pose_copy.dart';

/// 地標場景 36 個姿勢的英文文案（簡短版，繁體中文為正本）。
const poseCopyEnLandmark = <String, PoseCopy>{
  'landmark-tower-palm': PoseCopy(
    name: 'Tower on your palm',
    body: PoseBodyCopy(
      head: 'Smile at the camera, not at the tower.',
      shoulders: 'Push the reaching shoulder forward, relax the other.',
      hands: 'Reach out with the palm up, right under the tower tip.',
      waist: 'Stand tall and turn slightly to keep a clean arm line.',
      legs: 'Feet staggered front to back, weight on the rear foot.',
    ),
    camera:
        'Tripod about 110 cm, 5–8 m away, tilted up; 10 s timer with burst.',
    framing: 'Full body, tower centered, palm overlapping the tower tip.',
    safety: 'Check behind you for steps and people while backing up.',
  ),
  'landmark-steps-sit': PoseCopy(
    name: 'Sitting on the plaza steps',
    body: PoseBodyCopy(
      head: 'Chin slightly down, head tilted, smile at the camera.',
      shoulders: 'Keep the shoulders down and open, not hunched.',
      hands: 'Both palms flat on the step behind you, elbows soft.',
      waist: 'Lean back a little, keep one long diagonal line.',
      legs: 'Cross the legs and angle them down onto the next step.',
    ),
    camera: 'Tripod about 80 cm, 4 m below the steps, tilted up; 10 s timer, burst of 5.',
    framing: 'Full body, steps as leading lines toward the landmark; watch white fabric for blown highlights.',
    safety: 'Sit only on dry, clean steps and stay out of the traffic path.',
  ),
  'landmark-map-find': PoseCopy(
    name: 'Finding the way with a map',
    body: PoseBodyCopy(
      head: 'Glance at the map, then look up at the landmark.',
      shoulders: 'Relax; don’t let the bag strap pull one side down.',
      hands: 'Hold the map at chest height, point at it with the other hand.',
      waist: 'Lean in slightly but keep your back straight.',
      legs: 'Stand with one foot half a step ahead, as if you just stopped.',
    ),
    camera: 'Tripod about 100 cm, 3.5 m away, burst on to catch the look-up moment.',
    framing: 'Full body on the left, landmark on the right; keep the map below your face.',
    safety: 'Stand off the main walkway, hold the map corners, keep your bag in front.',
  ),
  'landmark-hat-wave': PoseCopy(
    name: 'Waving the hat',
    body: PoseBodyCopy(
      head: 'Face the camera with a big open smile.',
      shoulders: 'Lift only the waving shoulder, relax the other.',
      hands: 'Wave the hat overhead with one hand, other hand on your hip.',
      waist: 'Lean away from the waving arm for a lively S-curve.',
      legs: 'Weight on the inner foot, the other toe lightly touching down.',
    ),
    camera: 'Tripod about 120 cm, 4 m away, 3 s timer with burst.',
    framing:
        'Full body on one third, landmark behind; leave room above the hat.',
    safety:
        'Check around you before waving and never chase a hat into the road.',
  ),
  'landmark-column-lean': PoseCopy(
    name: 'Leaning on the column',
    body: PoseBodyCopy(
      head: 'Chin slightly up, eyes on the building’s top.',
      shoulders: 'Rest the near shoulder lightly on the stone.',
      hands: 'One hand on the column, the other hanging or holding the dress.',
      waist: 'Turn sideways and let the back curve naturally.',
      legs: 'Cross the ankles, planted foot steady, other toe on the ground.',
    ),
    camera:
        'Tripod about 110 cm, 3–4 m away, tilted up, phone held vertically.',
    framing: 'Full body with the column as a vertical line; keep your sandals in frame.',
    safety: 'Check for signs banning contact; step slowly on loose stones.',
  ),
  'landmark-peace-sign': PoseCopy(
    name: 'Peace sign selfie',
    body: PoseBodyCopy(
      head: 'Tilt your head about 15° with a sweet smile.',
      shoulders: 'Relax, raising the tilted side a little.',
      hands: 'Two V signs beside your face, palms to the camera.',
      waist: 'Stand tall, facing the camera or turned slightly.',
      legs: 'Out of frame; just stand steady.',
    ),
    camera: 'Half-body shot, eye level about 140 cm, 1.2–1.5 m away, burst on.',
    framing: 'Waist up, landmark above your head without a spire on top of it.',
    safety: 'Wait for gaps in the crowd and keep your phone away from bumps.',
  ),
  'landmark-suitcase-walk': PoseCopy(
    name: 'Walking to the landmark',
    body: PoseBodyCopy(
      head: 'Turn slightly to show a bit of profile, eyes on the landmark.',
      shoulders: 'Relaxed; the suitcase side drifts back naturally.',
      hands: 'Pull the suitcase with one hand, brush your hair back with the other.',
      waist: 'Back straight, body facing the landmark.',
      legs: 'Normal stride, catch the moment one heel lifts.',
    ),
    camera: 'Tripod about 110 cm, 5 m behind you, burst from your first step.',
    framing: 'Full body in the lower half, landmark far above, path as a leading line.',
    safety: 'Walk the route first for tile gaps, and slow down on wet ground.',
  ),
  'landmark-wish-fountain': PoseCopy(
    name: 'Wishing at the fountain',
    body: PoseBodyCopy(
      head: 'Close your eyes gently, face slightly down.',
      shoulders: 'Drop and relax the shoulders.',
      hands: 'Palms pressed together at the chest, elbows slightly out.',
      waist: 'Stand upright with your back to the fountain.',
      legs: 'Feet together or slightly apart, away from the wet edge.',
    ),
    camera:
        'Half-body shot, tripod about 120 cm, 2 m away, 10 s timer with burst.',
    framing: 'Waist up with the fountain spray behind; tap your face to expose for it.',
    safety: 'Wet ground is slippery; never step back toward the pool.',
  ),
  'landmark-arch-frame': PoseCopy(
    name: 'Framed by the archway',
    body: PoseBodyCopy(
      head: 'Chin slightly down, calm smile, like a figure in a painting.',
      shoulders: 'Open the shoulders, front shoulder slightly back.',
      hands: 'Rest both hands lightly on the door frames.',
      waist: 'Stand tall and twist about 20°.',
      legs: 'Stand in the center, one foot a bit forward, knees soft.',
    ),
    camera: 'Tripod about 120 cm, 4–5 m from the arch, level; 10 s timer with burst.',
    framing: 'Full body with the whole arch visible; focus on your face for the bright outside.',
    safety: 'It is a walkway, so shoot fast and touch the stone gently.',
  ),
  'landmark-plaza-bench': PoseCopy(
    name: 'Plaza bench',
    body: PoseBodyCopy(
      head: 'Turn toward the landmark, profile to the camera.',
      shoulders: 'Relax and lean lightly on the backrest.',
      hands: 'Hold the camera in your lap with both hands.',
      waist: 'Sit back against the bench, back fairly straight.',
      legs: 'Legs together or crossed, toes angled forward.',
    ),
    camera: 'Tripod about 90 cm, 3–4 m away, 10 s timer with burst.',
    framing:
        'Full body on one third, landmark on the other side, headroom above.',
    safety: 'Tuck your feet in for passersby and keep an eye on your bags.',
  ),
  'landmark-pigeons': PoseCopy(
    name: 'Feeding the pigeons',
    body: PoseBodyCopy(
      head: 'Smile down at the pigeons, beret clear of your eyes.',
      shoulders: 'Lean forward slightly, reaching shoulder forward.',
      hands: 'Scatter feed with one palm up, other hand on your knee.',
      waist: 'Hinge from the hips, keep the back straight.',
      legs: 'Crouch low with both feet flat, coat hem out of the way.',
    ),
    camera: 'Tripod about 70 cm, 3 m away, burst of 10 or more shots.',
    framing:
        'Full body, pigeons in the foreground, landmark partly visible behind.',
    safety: 'Check that feeding is allowed and stand up slowly with a hand on your knee.',
  ),
  'landmark-river-rail': PoseCopy(
    name: 'Riverside railing',
    body: PoseBodyCopy(
      head: 'Look back at the camera, hat brim off your eyes.',
      shoulders: 'Drop the shoulders and lean beside the railing.',
      hands: 'Elbows on the rail, fingers loosely clasped.',
      waist: 'Lean in a little and twist back for a soft curve.',
      legs: 'Cross one foot in front of the other, weight steady.',
    ),
    camera:
        'Tripod about 110 cm, 3.5 m away at an angle, landscape or vertical.',
    framing: 'Full body on one third, river and landmark opposite, horizon on the lower third.',
    safety: 'Stay inside the railing and hold your hat in strong wind.',
  ),
  'landmark-scarf-side': PoseCopy(
    name: 'Scarf profile',
    body: PoseBodyCopy(
      head: 'Profile toward the landmark, chin slightly tucked.',
      shoulders: 'Shrug just a hint for warmth, neck relaxed.',
      hands: 'Hold both sides of the scarf at your neck.',
      waist: 'Stand tall and turn slightly toward the landmark.',
      legs: 'Out of frame; keep your knees soft.',
    ),
    camera: 'Half-body shot, about 140 cm high, 1.5–2 m away, burst for the breath cloud.',
    framing: 'Waist up with space in front of your face; a dark background shows the breath.',
    safety: 'Set the timer before putting gloves on, and bring a power bank in the cold.',
  ),
  'landmark-tickets': PoseCopy(
    name: 'Showing the tickets',
    body: PoseBodyCopy(
      head: 'Wink one eye and smile proudly at the camera.',
      shoulders: 'Keep the shoulders down while raising your hands.',
      hands: 'Hold one ticket in each hand beside your face, facing the lens.',
      waist: 'Stand tall, facing the camera.',
      legs: 'Out of frame; weight between both feet.',
    ),
    camera:
        'Half-body shot, about 140 cm high, 1.3 m away, 5 s timer with burst.',
    framing:
        'Waist up with tickets beside your face and the museum wall behind.',
    safety: 'Put the tickets away right after and stay clear of the entrance.',
  ),
  'landmark-steps-run': PoseCopy(
    name: 'Running up the steps',
    body: PoseBodyCopy(
      head: 'Look back at the camera and laugh while running.',
      shoulders: 'Relaxed, swinging naturally with your steps.',
      hands: 'Lift the skirt hem just above your feet.',
      waist: 'Stay tall with a slight forward lean.',
      legs: 'Quick small steps up, flat shoes, catch one foot mid-step.',
    ),
    camera: 'Tripod about 80 cm, 6 m below the steps, tilted up, burst on.',
    framing: 'Full body, steps leading to the landmark, headroom above the top step.',
    safety:
        'Skip it if the steps are wet or leafy, and walk the steps once first.',
  ),
  'landmark-low-wall': PoseCopy(
    name: 'Sitting on the low wall',
    body: PoseBodyCopy(
      head: 'Profile with a soft smile, eyes in the distance.',
      shoulders: 'Relaxed, torso upright.',
      hands: 'Rest both hands on the wall beside you.',
      waist: 'Sit tall, leaning back just a little.',
      legs: 'Cross the ankles and let the legs hang, skirt over the knees.',
    ),
    camera: 'Tripod about 90 cm, 3 m away, phone in landscape, 10 s timer.',
    framing: 'Full body on one third with the wall as a horizontal line; keep your feet in frame.',
    safety:
        'Check the wall for dirt or damp and slide down instead of jumping.',
  ),
  'landmark-look-up': PoseCopy(
    name: 'Looking up at the building',
    body: PoseBodyCopy(
      head: 'Tilt back about 30°, mouth slightly open in awe.',
      shoulders: 'Open and drop the shoulders.',
      hands: 'Clasp both hands behind your back.',
      waist: 'Stand tall without leaning your whole body back.',
      legs: 'Feet shoulder-width, knees soft.',
    ),
    camera: 'Tripod about 70 cm, 5–6 m away, tilted up, vertical, 10 s timer with burst.',
    framing: 'You in the lower third, the building in the upper two thirds; use the grid for straight lines.',
    safety: 'Stop before looking up and stay away from roads and step edges.',
  ),
  'landmark-postcard': PoseCopy(
    name: 'Writing a postcard',
    body: PoseBodyCopy(
      head: 'Look up at the camera, thinking of the next line.',
      shoulders: 'Relaxed and leaning slightly toward the table.',
      hands: 'Pen tip at your mouth, other hand holding the postcard.',
      waist: 'Lean in a little, comfortable posture.',
      legs: 'Under the table, out of frame.',
    ),
    camera: 'Half-body shot, tripod about 40 cm above the table, 1.5 m away, angled down.',
    framing: 'Waist up with the postcard in the foreground and the landmark in a corner.',
    safety: 'Check the table is stable and keep drinks and gear away from the edge.',
  ),
  'landmark-tower-push': PoseCopy(
    name: 'Pushing the tower over',
    body: PoseBodyCopy(
      head: 'Chin down, frown and grit your teeth for effort.',
      shoulders: 'Drive both shoulders forward.',
      hands:
          'Arms straight out, palms forward, aimed at the tower’s upper part.',
      waist: 'Lean the whole torso forward.',
      legs: 'Front knee bent, back leg straight, like a lunge.',
    ),
    camera:
        'Tripod about 100 cm, 6–8 m away, tilted up, 10 s timer with burst.',
    framing: 'Full body, tower centered, hands overlapping the tower body.',
    safety:
        'Leaning forward is trippy, so check the ground and stay off roads.',
  ),
  'landmark-map-open': PoseCopy(
    name: 'Opening the map',
    body: PoseBodyCopy(
      head: 'Turn toward the landmark behind you, cap brim slightly up.',
      shoulders: 'Open the shoulders to the width of the map.',
      hands: 'Hold the paper map open at your chest by both edges.',
      waist: 'Stand tall and twist back a little.',
      legs: 'Out of frame; feet apart and steady.',
    ),
    camera:
        'Half-body shot, about 125 cm high, 1.8 m away, 10 s timer with burst.',
    framing: 'Waist up, map in the lower half, landmark over your shoulder.',
    safety: 'Stand out of foot traffic and hold the corners tight in wind.',
  ),
  'landmark-backpack-pass': PoseCopy(
    name: 'Backpack stroll',
    body: PoseBodyCopy(
      head: 'Turn to the side, curious look at the landmark.',
      shoulders: 'Let the backpack weight settle the shoulders naturally.',
      hands: 'Hold both shoulder straps, thumbs hooked.',
      waist: 'Stay upright and don’t lean back.',
      legs: 'Walk across at a normal pace in sturdy hiking shoes.',
    ),
    camera: 'Tripod about 110 cm, 4.5 m away, burst from left to right.',
    framing: 'Full body in the lower third, more space ahead of your walking direction.',
    safety: 'Watch for bikes and don’t stop mid-crowd or cross roads while looking up.',
  ),
  'landmark-plaza-cross-legs': PoseCopy(
    name: 'Sitting on the plaza floor',
    body: PoseBodyCopy(
      head: 'Look up at the camera with a big smile.',
      shoulders: 'Relaxed, leaning forward slightly onto your knees.',
      hands: 'Hands on your knees, the camera next to you.',
      waist: 'Keep your back straight even on the ground.',
      legs: 'Sit cross-legged and tidy the shirt hem.',
    ),
    camera: 'Tripod about 50 cm, 3 m away, tilted up, 10 s timer with burst.',
    framing: 'Full body in the lower third, landmark towering above, camera beside you in frame.',
    safety:
        'Check the ground is clean and not hot, and sit away from the walkway.',
  ),
  'landmark-pillar-stand': PoseCopy(
    name: 'Standing by the pillar',
    body: PoseBodyCopy(
      head: 'Gaze into the distance, chin slightly up.',
      shoulders: 'Lean one shoulder on the pillar, relax the other.',
      hands: 'Hands in your pockets, thumbs out.',
      waist: 'Let the pillar share some of your weight.',
      legs: 'Cross the ankles, planted foot steady.',
    ),
    camera: 'Tripod about 110 cm, 4 m away, tilted up, phone vertical.',
    framing: 'Full body with the pillar to one side and open space in your gaze direction.',
    safety: 'Check signs before leaning and keep your weight on your own feet.',
  ),
  'landmark-camera-strap': PoseCopy(
    name: 'Camera on the chest',
    body: PoseBodyCopy(
      head: 'Smile at the camera with your head level.',
      shoulders: 'Relaxed; don’t let the strap pull them up.',
      hands: 'One hand under the camera, the other resting on its side.',
      waist: 'Stand tall, facing or slightly turned.',
      legs: 'Out of frame; feet apart and balanced.',
    ),
    camera:
        'Half-body shot, about 125 cm high, 1.6 m away, 5 s timer with burst.',
    framing:
        'Waist up with the camera at center and the landmark above or beside.',
    safety:
        'Take the camera off when your neck tires and keep it close in crowds.',
  ),
  'landmark-point-top': PoseCopy(
    name: 'Pointing to the top',
    body: PoseBodyCopy(
      head: 'Tilt up toward the tower top, mouth slightly open.',
      shoulders: 'Lift the pointing shoulder, relax the other.',
      hands: 'Point at the top in line with your eyes, other hand in a pocket.',
      waist: 'Stand tall and lean back just a bit.',
      legs: 'Feet shoulder-width, knees soft.',
    ),
    camera: 'Tripod about 80 cm, 6 m away, tilted up, vertical, burst of 10.',
    framing: 'Full body in the lower third, finger line leading up to an uncropped tower top.',
    safety: 'Stop walking before you look up and mind people next to you.',
  ),
  'landmark-bridge-walk': PoseCopy(
    name: 'Strolling on the bridge',
    body: PoseBodyCopy(
      head: 'Profile toward the river, chin slightly in the scarf.',
      shoulders: 'Relaxed, coat falling naturally.',
      hands: 'Hands in the coat pockets, arms close.',
      waist: 'Stay upright without looking down.',
      legs: 'Walk at a stroll, one heel lifting slightly.',
    ),
    camera: 'Tripod about 110 cm, 5.5 m away, burst for the first 8 steps.',
    framing: 'Full body in the lower third, bridge railings and landmark as leading lines.',
    safety: 'Stay on the sidewalk, away from the road, and keep the tripod out of the path.',
  ),
  'landmark-steps-think': PoseCopy(
    name: 'Thinking on the steps',
    body: PoseBodyCopy(
      head: 'Gaze far away, chin resting on your hands.',
      shoulders: 'Let them drop; don’t push them up with your elbows.',
      hands: 'Cup your chin, elbows on your knees.',
      waist: 'Lean forward a little with a soft round back.',
      legs: 'Feet flat on the lower step, knees bent.',
    ),
    camera:
        'Half-body shot, about 120 cm high, 2.5 m below the steps, 10 s timer.',
    framing: 'Waist up off center, steps and landmark behind, extra space where you look.',
    safety: 'Check for a rail behind you and don’t sit near the edge.',
  ),
  'landmark-bike-wave': PoseCopy(
    name: 'Cycling past',
    body: PoseBodyCopy(
      head: 'Look at the camera and smile as you wave.',
      shoulders: 'Relaxed, raise only the waving shoulder.',
      hands: 'One hand steady on the handlebar, the other waving.',
      waist: 'Stay balanced and upright.',
      legs: 'Pedal gently at a slow, stoppable speed.',
    ),
    camera: 'Tripod about 90 cm, 5 m from your path, burst of 15 or more or ask a friend.',
    framing: 'Full body with both wheels, more space ahead of the bike.',
    safety: 'Ride slowly, keep to clear paths and don’t stare at the camera too long.',
  ),
  'landmark-arch-exit': PoseCopy(
    name: 'Walking out of the arch',
    body: PoseBodyCopy(
      head: 'Chin slightly down, look at the camera with a light smile.',
      shoulders: 'Open and upright as you step out.',
      hands: 'Straighten your coat front with one hand, other swinging.',
      waist: 'Stand tall with a slight turn.',
      legs: 'One foot outside, one still under the arch, steady pace.',
    ),
    camera: 'Tripod about 100 cm, 4 m from the exit, burst from mid-arch.',
    framing: 'Full body inside the arch curve; expose for your face as the arch is dark.',
    safety: 'Don’t linger in the passage and watch the uneven ground.',
  ),
  'landmark-wall-steps': PoseCopy(
    name: 'Resting on the city wall',
    body: PoseBodyCopy(
      head: 'Tilt your head toward the camera with a warm smile.',
      shoulders: 'Open and relaxed, no shrugging.',
      hands: 'Both palms on the step behind, elbows soft.',
      waist: 'Lean back into a relaxed diagonal.',
      legs: 'Stretch the legs out and cross the ankles.',
    ),
    camera: 'Tripod about 70 cm, 3.5 m away, phone in landscape, 10 s timer.',
    framing:
        'Full body on one third, steps leading diagonally, headroom above.',
    safety: 'Check the old steps for moss and pull your legs in for passersby.',
  ),
  'landmark-coffee-sip': PoseCopy(
    name: 'Coffee at the landmark',
    body: PoseBodyCopy(
      head: 'Sip and glance sideways at the landmark behind you.',
      shoulders: 'Relaxed, drinking elbow close to your side.',
      hands: 'Take-out cup near your mouth, other hand in a pocket.',
      waist: 'Stand tall and turn slightly.',
      legs: 'Out of frame; weight on one foot.',
    ),
    camera:
        'Half-body shot, about 125 cm high, 1.5 m away, 5 s timer with burst.',
    framing:
        'Waist up off center, landmark behind; turn the cup logo as you like.',
    safety: 'Hold hot coffee steadily, don’t walk and drink, and bin the cup after.',
  ),
  'landmark-leap-split': PoseCopy(
    name: 'Leaping at the landmark',
    body: PoseBodyCopy(
      head: 'Look forward and laugh; don’t look down.',
      shoulders: 'Keep the shoulders back and torso upright.',
      hands: 'One arm forward, the other back, fingers spread.',
      waist: 'Brace your core so you don’t tilt.',
      legs: 'Push off and split the legs front and back.',
    ),
    camera:
        'Tripod about 60 cm, 4 m away, tilted up, fastest burst, 10 s timer.',
    framing: 'Full body centered, with room above your hands and the ground in frame.',
    safety:
        'Warm up, check for flat ground and people, and land with bent knees.',
  ),
  'landmark-statue-mimic': PoseCopy(
    name: 'Mimicking the statue',
    body: PoseBodyCopy(
      head: 'Straight face, look where the statue looks.',
      shoulders: 'Open and upright, raised side in line with the arm.',
      hands: 'One hand high, the other on your hip.',
      waist: 'Twist to match the statue and hold still.',
      legs: 'Stagger the feet, weight on the back one.',
    ),
    camera: 'Tripod about 110 cm, 4 m away, 10 s timer, shoot 3 to 5 frames.',
    framing: 'Full body beside the statue; both poses visible without overlap.',
    safety: 'Don’t climb or touch the statue and keep behind any barrier line.',
  ),
  'landmark-guidebook': PoseCopy(
    name: 'Reading the guidebook',
    body: PoseBodyCopy(
      head: 'Look up at the landmark as if comparing it to the book.',
      shoulders: 'Relaxed, book elbow near your side.',
      hands:
          'Hold the open guidebook, push your glasses up with the other hand.',
      waist: 'Lean forward slightly, focused.',
      legs: 'Out of frame; weight on one foot.',
    ),
    camera:
        'Half-body shot, about 125 cm high, 2 m away, 10 s timer with burst.',
    framing: 'Waist up with the book low and the landmark to one side; watch glasses glare.',
    safety: 'Don’t block the path and don’t walk while reading.',
  ),
  'landmark-night-lights': PoseCopy(
    name: 'Night silhouette',
    body: PoseBodyCopy(
      head: 'Tilt up toward the lit landmark, relaxed.',
      shoulders: 'Drop the shoulders, stand sideways for a clear outline.',
      hands: 'Hands in the coat pockets, elbows close.',
      waist: 'Stand upright in clean profile.',
      legs: 'Feet staggered and perfectly still.',
    ),
    camera: 'Tripod required, about 110 cm, 5 m away, night mode, hold still 2–3 s after the timer.',
    framing: 'Full body in the lower third, expose for the lights so you become a silhouette.',
    safety:
        'Place the tripod out of the path and avoid backing into dark areas.',
  ),
  'landmark-suitcase-sit': PoseCopy(
    name: 'Sitting on the suitcase',
    body: PoseBodyCopy(
      head: 'Smile at the camera with your head tilted.',
      shoulders: 'Relaxed, leaning slightly forward.',
      hands: 'Rest both hands on your knees.',
      waist: 'Sit upright in the middle of the case.',
      legs: 'One foot on the ground, the other leg stretched out.',
    ),
    camera: 'Tripod about 90 cm, 3 m away, 10 s timer with burst.',
    framing: 'Full body on one third, the whole suitcase and the landmark behind you.',
    safety: 'Make sure the case holds your weight and the wheels are locked on flat ground.',
  ),
  'landmark-duo-heads-together': PoseCopy(
    name: 'Heads together at the landmark',
    body: PoseBodyCopy(
      head: 'Heads touching, both smiling at the camera.',
      shoulders: 'Inner shoulders press together; outer ones drop.',
      hands: 'Wrap an arm around the other\'s waist and give a thumbs-up with the free hand.',
      waist: 'Stand tall and lean in without tilting.',
      legs: 'Feet hip-width apart, weight even.',
    ),
    camera: 'Tripod about 100 cm, 5 m away; timer plus burst after settling.',
    framing: 'Full body of both with the landmark on the right and unblocked by heads.',
    safety:
        'Shoot at quiet times, keep clear of walkways and follow tripod rules.',
  ),
  'landmark-duo-hold-spire': PoseCopy(
    name: 'Holding up the spire',
    body: PoseBodyCopy(
      head: 'The holder looks at the tip; the partner laughs at the holder.',
      shoulders: 'The holder raises the arm and lifts the shoulder; the partner relaxes toward them.',
      hands: 'The left person stretches the arm with fingers spread toward the tip; the right person gives a thumbs-up and puts a hand on the hip.',
      waist: 'The holder stands tall with a slight lean back; the partner leans in.',
      legs: 'The holder plants both feet; the partner stands wide with a low centre of gravity.',
    ),
    camera: 'Tripod about 50 cm, 6 m away, aimed up; align the hand with the tip first, then use the timer.',
    framing:
        'Full body of both with the landmark top in frame and hand aligned.',
    safety: 'Fix the tripod first, then adjust your positions; never climb rails to line up.',
  ),
  'landmark-duo-plaza-map': PoseCopy(
    name: 'Checking the map on the plaza',
    body: PoseBodyCopy(
      head: 'Heads close over the map; one looks up in the pointing direction.',
      shoulders: 'Relax the shoulders and lean slightly forward.',
      hands: 'The left person spreads the map; the right person points and steadies a corner.',
      waist: 'Stand tall and lean slightly toward the map.',
      legs: 'Feet hip-width apart with weight on the soles.',
    ),
    camera: 'Tripod about 120 cm, 3 m away; discuss naturally while the timer and burst run.',
    framing: 'Waist-up with hands and map complete on the left third, landmark visible on the right.',
    safety: 'Stand at the plaza edge, hold the map firmly in wind and keep bags in front.',
  ),
  'landmark-duo-steps-back': PoseCopy(
    name: 'Walking up the steps hand in hand',
    body: PoseBodyCopy(
      head: 'The front person glances back at the camera; the other looks at the landmark.',
      shoulders: 'Relax the shoulders, the looking-back one turning slightly.',
      hands: 'Hold the inner hands; outer hands swing or carry a small bag.',
      waist: 'Lean slightly forward while climbing.',
      legs: 'Step up together with the same foot, firmly planted.',
    ),
    camera: 'Tripod about 130 cm at the foot of the steps, 6 m away, aimed slightly down; timer plus burst.',
    framing: 'Full body of both with the steps leading to the landmark above.',
    safety: 'Walk slowly, use the handrail and never stop mid-staircase blocking others.',
  ),
  'landmark-duo-father-travel': PoseCopy(
    name: 'Father and daughter travel portrait',
    body: PoseBodyCopy(
      head: 'Both smile at the camera, heads leaning toward each other.',
      shoulders:
          'The daughter lowers the shoulder near her father; he stays relaxed.',
      hands: 'She links his arm; he holds a travel hat in the other hand or rests it on hers.',
      waist: 'Stand tall and lean in naturally.',
      legs: 'Feet hip-width apart, inner feet close.',
    ),
    camera: 'Tripod about 100 cm, 5 m away; timer plus burst.',
    framing: 'Full body on the right third with the landmark on the left, no lines through the heads.',
    safety:
        'Pick stable ground away from edges and rest first if anyone is tired.',
  ),
  'landmark-duo-hat-toss': PoseCopy(
    name: 'Tossing hats together',
    body: PoseBodyCopy(
      head: 'Both look up at the hats, laughing with eyes open.',
      shoulders: 'Relax the shoulders and let the arms carry them upward.',
      hands:
          'Each tosses a hat with the near hand while the other arm balances.',
      waist: 'Stand tall, leaning slightly back with a firm core.',
      legs: 'Feet hip-width apart with soft knees.',
    ),
    camera: 'Tripod about 50 cm, 5 m away, aimed up, burst on; toss when the timer ends.',
    framing: 'Full body of both with the hats and landmark above, space above heads.',
    safety: 'Use open ground away from people and never chase a hat toward roads or pools.',
  ),
  'landmark-group-two-rows': PoseCopy(
    name: 'Crouching row in front, standing row behind',
    body: PoseBodyCopy(
      head: 'Everyone smiles at the camera; front heads tilt up and back heads tilt down.',
      shoulders: 'Back-row people rest a hand on the front-row shoulders.',
      hands: 'Front people make a peace sign and prop the other hand on knees; back people make a peace sign and rest the other hand on friends.',
      waist: 'Keep a straight back while crouching and lean slightly forward behind them.',
      legs:
          'Crouch flat-footed in front; stand hip-width apart behind the gaps.',
    ),
    camera: 'Tripod about 90 cm, 6 m away, landscape; front row first, back row after.',
    framing:
        'Full body of both rows, group low-centre with the landmark behind.',
    safety: 'Do not crouch too long and avoid leaning your weight on friends.',
  ),
  'landmark-group-plaza-family': PoseCopy(
    name: 'Family portrait on the plaza',
    body: PoseBodyCopy(
      head: 'Everyone smiles with heads leaning in; the seated elders look the most relaxed.',
      shoulders: 'Back-row people rest hands on the elders\' shoulders; front people lean back.',
      hands: 'The elders fold hands in the lap; the adults put one hand on the elders and one behind a neighbour.',
      waist: 'Elders sit tall; the back row leans slightly forward.',
      legs: 'Elders keep feet together; the others stand hip-width apart clear of hems.',
    ),
    camera: 'Tripod about 100 cm, 6 m away, landscape; seat the elders first.',
    framing: 'Full body of all in the lower half with the landmark above.',
    safety: 'Seat elders on sturdy chairs on even paving and avoid crowded or construction areas.',
  ),
  'landmark-group-mass-jump': PoseCopy(
    name: 'Everyone jumps at the landmark',
    body: PoseBodyCopy(
      head: 'Laugh at the camera or the sky with eyes open.',
      shoulders: 'Let the arms lift the shoulders rather than shrugging.',
      hands: 'Both arms overhead; the end people open their outer arms.',
      waist: 'Sink the waist, then stay tall mid-air.',
      legs: 'Jump together, toes relaxed, and land with soft knees.',
    ),
    camera:
        'Tripod about 50 cm, 7 m away, aimed up, burst on; jump on the count.',
    framing: 'Full body with space above and below, group on the lower third and the landmark centred above.',
    safety: 'Jump on flat ground away from pools and steps with an arm\'s distance between you.',
  ),
  'landmark-group-point-up': PoseCopy(
    name: 'Pointing up at the landmark',
    body: PoseBodyCopy(
      head: 'Everyone looks up at the top in awe, faces three-quarters toward the camera.',
      shoulders: 'The pointing-side shoulder lifts a little, roughly level across the group.',
      hands: 'One arm points at the tip; the other hangs or rests behind a neighbour.',
      waist: 'Stand tall and lean slightly back without wobbling.',
      legs: 'Feet hip-width apart with weight centred.',
    ),
    camera:
        'Tripod about 60 cm, 6 m away, aimed up, landscape; timer plus burst.',
    framing: 'Full body of all in the lower third with the whole landmark tip above.',
    safety: 'Rest your neck between shots and never step back into a road.',
  ),
};
