-- Original practice prose. Short, light, a little silly. Used by zones and by
-- the side-quest generators. Sentences are plain ASCII so byte columns are
-- simple.

local M = {}

M.sentences = {
  "The innkeeper keeps a spare key under the third barrel from the left.",
  "Every morning the baker counts her loaves twice, just to be sure.",
  "A fox crossed the bridge, looked back once, and kept walking.",
  "The old map had a coffee stain exactly where the treasure should be.",
  "Nobody remembers who planted the oak, but everyone sits under it.",
  "The river was slow today, as if it had somewhere better to be tomorrow.",
  "Our guide claimed he had never been lost, only temporarily elsewhere.",
  "Three crows argued about a shiny button until the wind took it.",
  "The lighthouse keeper writes letters to ships that never answer.",
  "She packed bread, cheese, a rope, and one very optimistic umbrella.",
  "The village clock runs four minutes fast, and nobody fixes it.",
  "A sign at the crossroads said north, then changed its mind.",
  "The wizard misplaced his spectacles while wearing them.",
  "Rain drummed on the roof like it wanted to be let in.",
  "The cart had one squeaky wheel and three very patient horses.",
  "He wrote the recipe down, then lost the paper inside the soup.",
  "The tower stairs have one hundred steps, and the last one is a lie.",
  "Bees hummed in the clover while the cows pretended not to notice.",
  "The scribe sharpened his quill and sighed at the blank page.",
  "Lanterns swung over the market as merchants shouted their prices.",
  "A small dragon napped on the warm stones of the chimney.",
  "The ferry leaves at noon, unless the ferryman is fishing.",
  "Moss grew thick on the north side of every stone in the valley.",
  "Her boots were muddy, her map was wet, and her spirit was fine.",
  "The blacksmith hums the same tune whenever the iron is ready.",
  "Two travelers shared one candle and three different opinions.",
  "The library smelled of dust, ink, and quiet determination.",
  "At dusk the frogs began their concert without asking anyone.",
  "The mayor gave a long speech about short speeches.",
  "A heron stood in the shallows, perfectly still, judging everyone.",
  "The wind carried the smell of pine and fresh bread from the hill.",
  "Our cart broke down twice, and the second time it seemed proud.",
  "The tavern sign creaked whenever someone told a bad joke.",
  "She found a coin in the well and decided not to make a wish.",
  "The goat ate the notice about not feeding the goat.",
  "Snow fell softly on the rooftops and on the sleeping cat.",
  "The minstrel knew six songs and played them in many orders.",
  "Fog rolled over the marsh like a slow grey blanket.",
  "He polished the brass bell until it showed his worried face.",
  "The postman delivers letters by boat when the road floods.",
}

M.paragraphs = {
  {
    "The road out of the village climbs a gentle hill.",
    "At the top there is a bench, a view, and usually a goat.",
    "Travelers rest there before the long walk to the coast.",
  },
  {
    "The market opens at dawn and closes when the baker runs out.",
    "Fishmongers shout, children chase pigeons, and nobody hurries.",
    "By noon the square smells of oranges and warm bread.",
  },
  {
    "Our boat was small, our oars were mismatched, and the lake was calm.",
    "We rowed in circles for an hour before anyone admitted it.",
    "The ducks were not impressed, but they followed us anyway.",
  },
  {
    "The archive keeps every letter the town has ever received.",
    "Most are about the weather, the harvest, or a missing cow.",
    "One is a love letter, and nobody knows who wrote it.",
  },
  {
    "Winter came early that year, and the river froze in a night.",
    "The children skated, the elders complained, and the dogs barked.",
    "By spring everyone agreed it had been a wonderful winter.",
  },
}

--- Lines for a short bulletin with mistakes and fixes (used by edit zones).
M.notes = {
  "Pack light, but never forget the rope.",
  "Water the plants before the long trip.",
  "Ask the ferryman about the evening tide.",
  "Return the borrowed lantern to the inn.",
  "Buy candles, flour, and a stronger padlock.",
  "Feed the cat, then feed the other cat.",
  "Check the bridge before crossing with the cart.",
  "Write to the cartographer about the missing island.",
}

return M
