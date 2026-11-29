-- Zone 2: Wordwood. w b e ge W B E, and counts.
local D = require("wov.dsl")

local function m(id, text, solution, par, hint)
  return D.move({ id = id, ft = "go", text = text, solution = solution, par = par, hint = hint })
end

local WORDS = { "w", "b", "e", "ge", "j", "k" }
local ALL = { "w", "b", "e", "ge", "W", "B", "E", "gE", "j", "k" }

return {
  id = "wordwood",
  name = "Wordwood",
  tagline = "Past the forest the trees grow letters. Hop word to word.",
  story = "Deeper in, every tree is a word of Go. Walking letter by letter is forbidden here, so you jump.",
  learn = "Jump by words (w b e ge) and by WORDs (W B E), and multiply jumps with counts like 3w.",
  skills = "w b e ge  W B E  3w",
  goal = "Reach the highlighted character",
  motions = ALL,
  giver = {
    name = "Wexley the Owl",
    portrait = {
      "   ,___,   ",
      "  ( ◉,◉ )  ",
      "  /)   )   ",
      "  ‾\"‾‾\"‾  ",
    },
  },
  forbid = {
    "h", "l", "<Left>", "<Right>", "<Up>", "<Down>", "<Home>", "<End>",
    "0", "^", "$", "f", "F", "t", "T", ";", ",", "/", "?", "<BS>", "<Space>",
  },
  quests = {
    {
      name = "Sapling Path",
      talk = {
        "Hoo. A walker. In Wordwood we don't go letter by letter, so h and l are banned. Rude, frankly.",
        "w hops to the start of the next word and b hops back. Brackets and dots count as words too, little ones.",
        "The trees here are Go code. Hop to each mark I've carved.",
      },
      teach = {
        keys = { { "w", "next word" }, { "b", "back a word" } },
        hands = "w is your left ring finger, b your left index reaching down. Right hand stays on j k for lines.",
        job = "Land on the highlighted character in each Go snippet.",
      },
      motions = { "w", "b", "j", "k" },
      challenges = {
        m("wordwood.q1.01", [[
▮user := ◎store.Find(id)]], "ww", 2, "w hops word by word. := is a word too."),
        m("wordwood.q1.02", [[
return ▮nil, ◎fmt.Errorf("not found")]], "ww", 2, "The comma is its own word."),
        m("wordwood.q1.03", [[
◎port := cfg.▮Port]], "bbbb", 4, "b goes back one word at a time."),
        m("wordwood.q1.04", [[
if err != nil {
    return ▮err
}
◎log.Println("saved")]], "ww", 2, "w crosses line breaks."),
        m("wordwood.q1.05", [[
ctx, ◎cancel := context.▮WithTimeout(ctx, 5*time.Second)]], "bbbb", 4, "Count the hops: . context := cancel"),
        m("wordwood.q1.06", [[
func (s *Server) ▮Start() ◎error {]], "ww", 2, "() is one word: a run of punctuation."),
      },
    },
    {
      name = "The Undergrowth",
      talk = {
        "Some words grow long. e lands on the last letter of a word, ge on the end of the word before.",
        "Capitals jump further. W B E treat everything between spaces as one WORD. Lovely for r.URL.Query().Get(\"id\").",
      },
      teach = {
        keys = { { "e", "word end" }, { "ge", "prev end" }, { "W", "next WORD" }, { "B", "back WORD" }, { "E", "WORD end" } },
        hands = "Hold Shift with your right pinky for W B E, so your left hand never leaves its keys.",
        job = "Reach each mark with the fewest hops.",
      },
      motions = ALL,
      challenges = {
        m("wordwood.q2.01", [[
▮config := loadConfi◎g(path)]], "eee", 3, "e lands on the last letter of a word."),
        m("wordwood.q2.02", [[
▮req.Header.Set("Accept", ◎"application/json")]], "W", 1, "W skips everything up to the next space."),
        m("wordwood.q2.03", [[
◎log.Printf("user %d: %v", id, ▮err)]], "BBBB", 4, "B walks back by WORDs: space to space."),
        m("wordwood.q2.04", [[
retrie◎s := ma▮xRetries]], "gege", 4, "ge lands on the end of the previous word."),
        m("wordwood.q2.05", [[
▮if err := json.NewDecoder(r.Body).Decode(&req)◎; err != nil {]], "EEEE", 4, "E jumps to the end of a WORD."),
        m("wordwood.q2.06", [[
mux := http.NewServeMux()
▮mux.HandleFunc("/users", listUsers)
mux.HandleFunc("/orders", ◎listOrders)]], "jW", 2, "Mix them: j down a line, then W."),
      },
    },
    {
      name = "Old Growth Grove",
      talk = {
        "Old growth. Long lines, longer branches.",
        "Counts work here too: 5w hops five words in two keys. Count first, then jump.",
      },
      teach = {
        keys = { { "3w", "3 words" }, { "2B", "2 WORDs back" }, { "4e", "4 ends" } },
        hands = "Count with your eyes and type with your fingers. Don't count out loud, the trees are listening.",
        job = "Reach each mark in about two keys.",
      },
      motions = ALL,
      counts = true,
      challenges = {
        m("wordwood.q3.01", [[
▮type Config struct { Addr string; ◎Debug bool }]], "7w", 2, "Count the words, including { and ;"),
        m("wordwood.q3.02", [[
◎timeout := time.Duration(cfg.▮TimeoutSec) * time.Second]], "3B", 2, "B counts WORDs. Three back."),
        m("wordwood.q3.03", [[
func ▮(h *Handler) ServeHTTP(w http.ResponseWriter, r ◎*http.Request) {]], "5W", 2, "W by W, then count them."),
        m("wordwood.q3.04", [[
▮for _, item := range items {
    tota◎l += item.Price * item.Qty
}]], "9e", 2, "e counts word ends: for _ , item := range items { total"),
        m("wordwood.q3.05", [[
    if len(name) > 64 {
        return ◎ErrNameTooLong
    }
    ▮user.Name = name]], "2b", 2, "b skips the line break: } is one word, then the error."),
        m("wordwood.q3.06", [[
▮resp, err := client.Do(req)
if err != nil {
    return nil, fmt.Errorf("fetch: %w", err)
}
defer ◎resp.Body.Close()]], "4jW", 3, "Jump the lines first, then the WORD."),
      },
    },
  },
  boss = {
    name = "Gnarlroot, the Tangled",
    talk = {
      "Gnarlroot has tangled six marks into one HTTP handler.",
      "You have sixty seconds. Count your lines with j, then hop along by words. Hoo-ever you like.",
    },
    teach = {
      keys = { { "w", "" }, { "e", "" }, { "W", "" }, { "E", "" }, { "j", "" }, { "5j", "" } },
      hands = "Remember: j and k keep your column.",
      job = "Hit all 6 marks in 60 seconds.",
    },
    counts = true,
    challenge = D.move({
      id = "wordwood.boss",
      ft = "go",
      time_limit = 60,
      text = [[
func (h *Handler) ▮CreateUser(w http.ResponseWriter, r *http.Request) {
    var req ◎CreateUserRequest
    if err := json.NewDecoder(r.Body).◎Decode(&req); err != nil {
        http.Error(w, "bad request", http.StatusBadRequest)
        return
    }
    user, err := h.store.◎Create(r.Context(), req.Name, req.Email)
    if err != nil {
        h.log.Error("create user", "err", ◎err)
        http.Error(w, "internal error", http.StatusInternalServerError)
        return
    }
    w.WriteHeader(◎http.StatusCreated)
    json.NewEncoder(w).Encode(use◎r)
}]],
      solution = { "7W", "j9w", "7E3j", "j4W", "5w3j", "W9e" },
      par = 19,
      hint = "j and k keep your column, so count the lines and then use W or E along the line.",
    }),
  },
}
