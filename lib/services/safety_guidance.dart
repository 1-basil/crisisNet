/// Short, plain steps shown with each alert. They have to make sense both
/// while the event is happening and in the hours after it.
const _guidance = <String, List<String>>{
  'earthquake': [
    'If the ground shakes: drop, take cover under a sturdy table and hold on',
    'Outdoors, stay clear of buildings, walls and power lines',
    'Once it stops, check for injuries and the smell of gas',
    'Use the stairs, not the lift',
    'Expect aftershocks',
  ],
  'flood': [
    'Move to higher ground',
    'Do not walk or drive through flood water',
    'Switch off electricity at the mains if you can reach it safely',
    'Keep away from streams, drains and riverbanks',
    'Boil or treat tap water until it is declared safe',
  ],
  'cyclone': [
    'Follow evacuation orders as soon as they are given',
    'Bring in or tie down anything loose outside',
    'Stay indoors, away from windows',
    'Do not go out when the eye passes, the wind returns',
    'Keep your phone, a torch and power banks charged',
  ],
  'tsunami': [
    'Move inland or to high ground now, on foot if roads are blocked',
    'Stay away from beaches, harbours and river mouths',
    'More waves can follow the first, and they can be larger',
    'Go back only when the authorities say it is safe',
  ],
  'fire': [
    'Leave early if you are told to, or if you feel unsafe',
    'Close doors and windows to keep smoke out',
    'Cover your nose and mouth with a damp cloth or a mask',
    'Keep the car facing out, with the keys and documents ready',
  ],
  'volcano': [
    'Stay out of the exclusion zone and river valleys',
    'In ash fall, stay indoors with doors and windows closed',
    'Outdoors, wear a mask and cover your skin and eyes',
  ],
  'landslide': [
    'Move away from the slide path, to the side and uphill',
    'Listen for cracking trees or rocks knocking together',
    'Stay away from the slope, more slides can follow',
  ],
  'industrial': [
    'Go indoors, close windows and turn off ventilation',
    'If told to leave, move across the wind, not with it',
    'Do not go near the site to look',
  ],
  'storm': [
    'Stay indoors and away from windows',
    'Unplug sensitive electronics',
    'Keep clear of trees, poles and fallen power lines',
  ],
  'heatwave': [
    'Drink water often, before you feel thirsty',
    'Stay in the shade or somewhere cool from noon to four',
    'Check on older neighbours and small children',
    'Confusion or hot dry skin is an emergency, call for help',
  ],
  'coldwave': [
    'Wear layers and cover your head and hands',
    'Never burn charcoal or run a generator indoors',
    'Check on older neighbours',
  ],
  'drought': [
    'Save water and follow local limits on use',
    'Store drinking water in clean, covered containers',
  ],
  'airQuality': [
    'Stay indoors with windows closed',
    'Avoid exercise outside',
    'Wear a well-fitting mask if you have to go out',
  ],
  'other': [
    'Follow instructions from local authorities',
    'Keep your phone charged and check for updates',
  ],
};

List<String> guidanceFor(String alertType) =>
    _guidance[alertType] ?? _guidance['other']!;

/// Splits instructions typed by an authority into steps, dropping any
/// numbering they added themselves.
List<String> parseSteps(String instructions) => instructions
    .split('\n')
    .map((l) => l.replaceFirst(RegExp(r'^\s*(\d+[.)]|[-•*])\s*'), '').trim())
    .where((l) => l.isNotEmpty)
    .toList();
