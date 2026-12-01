import Foundation

/// Rilo's "do this instead" ideas. Real, specific, short, in Rilo's voice:
/// an action + a thing + an amount ("shoot 50 free throws in your
/// driveway"), never on a screen.
/// None need money, a car or an adult. An idea only ever shows if they
/// picked what it needs (a tile, a follow-up detail, their "why"), so Rilo
/// never suggests a hobby they don't have. Night ideas (9pm–6am) are only
/// quiet, at-home ones.
nonisolated struct Idea: Equatable, Sendable {
    enum Place: String, Sendable { case home, out, either }
    enum When: String, Sendable { case day, night, any }

    let text: String
    /// about how long, in min. When the text says a time ("for 10 min",
    /// "a 20 min walk") this is that time (FlowCheck holds it to it).
    let minutes: Int
    let place: Place
    let when: When
    /// what it needs: a tile id ("sports"), or "why" for goal ideas
    let tile: String
    /// a follow-up detail it needs ("basketball"), or the why ("sleep more")
    let detail: String?
    /// needs somewhere to practice at home (sports' second question)
    var needsHome = false
}

nonisolated enum IdeaBank {
    // MARK: building the list

    typealias Row = (String, Int, Idea.Place, Idea.When)

    /// ideas any pick of this tile can have
    private static func t(_ tile: String, _ rows: [Row]) -> [Idea] {
        rows.map { Idea(text: $0.0, minutes: $0.1, place: $0.2, when: $0.3, tile: tile, detail: nil) }
    }

    /// ideas that need one follow-up detail (and maybe somewhere to practice at home)
    private static func t(_ tile: String, _ detail: String, home: Bool = false, _ rows: [Row]) -> [Idea] {
        rows.map { Idea(text: $0.0, minutes: $0.1, place: $0.2, when: $0.3, tile: tile, detail: detail, needsHome: home) }
    }

    private static func why(_ goal: String, _ rows: [Row]) -> [Idea] {
        rows.map { Idea(text: $0.0, minutes: $0.1, place: $0.2, when: $0.3, tile: "why", detail: goal) }
    }

    /* THE RULES (Ethan, Nov 30):
       - nothing on a screen, ever: no phone, computer, tablet, tv,
         console or camera app. That goes for making things too: filming,
         editing, photos, beats and coding get off-screen versions (plan a
         video shot by shot on paper, write a beat on paper, sketch an
         app's screens on paper, write code on paper)
       - every idea = a specific action + a specific thing + an amount or a
         time ("shoot 50 free throws in your driveway"), never "work on your
         skills?" / "read something?" / "try something new?"
       - never assume what they have or did ("your favorite book", "today's
         notes", "the part you always mess up"): general words instead
       - `minutes` = the time the text says, when it says one
       - at least 10 per tile and per detail; night (9pm+) = quiet, at home
       FlowCheck holds every idea to these. */
    static let ALL: [Idea] = Array([
        // MARK: sports (any sport, or one Rilo has no list for)
        t("sports", [
            ("do 3 sets of 15 pushups", 5, .home, .any),
            ("hold a plank 3 times, 45 sec each", 5, .home, .any),
            ("run 10 sprints of 20 yards, walk back between", 15, .out, .day),
            ("do 50 squats and 50 lunges, split up however you want", 15, .home, .day),
            ("jump rope or do jumping jacks, 3 rounds of 1 min", 5, .either, .day),
            ("stretch your hamstrings and hips for 10 min", 10, .home, .any),
            ("do 5 sets of 20 calf raises on a stair", 5, .home, .any),
            ("go for a 15 min jog around your block", 15, .out, .day),
            ("do 4 rounds of 30 sec high knees, 30 sec rest", 5, .home, .day),
            ("do 3 sets of 20 sit-ups", 5, .home, .any),
            ("balance on one leg, 1 min each side, 3 rounds", 5, .home, .night),
            ("do 10 min of slow stretching on the floor before bed", 10, .home, .night),
        ]),
        t("sports", "basketball", [
            ("practice your crossover for 10 min, 50 each hand", 10, .either, .day),
            ("do 3 sets of 1 min stationary dribbling, each hand", 5, .either, .day),
            ("make 50 layups at a court near you, 25 each hand", 30, .out, .day),
            ("shoot 100 shots at a court near you, 20 from 5 spots", 30, .out, .day),
            ("do 5 sets of defensive slides across the room", 5, .home, .day),
            ("do 3 sets of 15 jump squats for your vertical", 5, .home, .day),
            ("do 5 min of low dribbles, switch hands every 30 sec", 5, .either, .day),
            ("do 50 ball wraps around your waist, both ways", 5, .home, .any),
            ("lie on your back and shoot 100 form flicks at the ceiling", 5, .home, .any),
            ("visualize 20 free throws, eyes closed, before bed", 5, .home, .night),
            ("stretch your hips and ankles for 10 min", 10, .home, .night),
        ]),
        t("sports", "basketball", home: true, [
            ("shoot 50 free throws in your driveway", 15, .home, .day),
            ("play around the world on your hoop, 3 rounds", 15, .home, .day),
            ("make 10 shots from 5 spots on your hoop", 15, .home, .day),
            ("do 30 mikan drill layups at your hoop", 5, .home, .day),
            ("shoot 25 bank shots off the backboard from each side", 15, .home, .day),
            ("play 2 games of horse against someone at home", 15, .home, .day),
            ("shoot 100 shots in your driveway and count your makes", 30, .home, .day),
            ("do 20 reverse layups on each side of your hoop", 15, .home, .day),
            ("hit 10 free throws in a row at your hoop", 15, .home, .day),
            ("shoot 50 elbow jumpers at your hoop", 15, .home, .day),
            ("do 3 rounds of 10 pull-up jumpers off the dribble", 15, .home, .day),
        ]),
        t("sports", "soccer", [
            ("juggle the ball for 10 min and beat your record", 10, .either, .day),
            ("do 50 weak-foot passes against a wall", 15, .either, .day),
            ("take 30 shots at a goal near you, 15 with each foot", 30, .out, .day),
            ("dribble through 6 shoes set up as cones, 10 times", 15, .either, .day),
            ("run 10 sprints of 30 yards, walk back between", 15, .out, .day),
            ("do 3 rounds of 30 sec toe taps on the ball", 5, .home, .day),
            ("do 100 inside-foot touches, side to side", 5, .home, .any),
            ("trap 20 passes off a wall with each foot", 15, .either, .day),
            ("roll the ball under your sole 50 times each foot", 5, .home, .any),
            ("do 3 sets of 10 single-leg squats on each leg", 5, .home, .any),
            ("stretch your hamstrings and hips for 10 min", 10, .home, .night),
        ]),
        t("sports", "football", [
            ("throw the ball at a wall and catch it 50 times", 15, .either, .day),
            ("run 5 routes, 4 times each, at the park", 30, .out, .day),
            ("do 3 rounds of quick feet over a line, 30 sec each", 5, .either, .day),
            ("do 50 pushups in as few sets as you can", 15, .home, .any),
            ("practice your stance and first step, 20 reps", 5, .either, .day),
            ("draw 3 football plays on paper", 15, .home, .any),
            ("do 10 sprints of 20 yards out of your stance", 15, .out, .day),
            ("do 3 sets of 20 squats and 10 jump squats", 5, .home, .day),
            ("jog 5 min with the ball tucked, switch hands every 30 sec", 5, .out, .day),
            ("hold a plank 3 times, 1 min each", 5, .home, .night),
            ("do 10 min of core: crunches, leg raises, side planks", 10, .home, .night),
        ]),
        t("sports", "golf", [
            ("putt 50 balls into a cup on the carpet", 15, .home, .any),
            ("chip 30 balls at a towel 10 steps away", 15, .either, .day),
            ("take 50 slow practice swings, focus on tempo", 15, .either, .day),
            ("hit 30 wedge shots at an open field", 30, .out, .day),
            ("hold your finish for 10 sec, 20 times", 5, .home, .any),
            ("make 10 putts in a row from 3 feet", 15, .home, .any),
            ("set up to the ball 20 times, check grip and stance", 5, .home, .any),
            ("hit 20 half swings with a towel under your arms", 15, .either, .day),
            ("putt 20 balls to a coin 10 feet away", 15, .home, .any),
            ("do 3 sets of 15 hip turns with a club on your shoulders", 5, .home, .night),
            ("stretch your shoulders and back for 10 min", 10, .home, .night),
        ]),
        t("sports", "baseball", [
            ("take 100 dry swings, focus on your load", 15, .either, .day),
            ("field 50 grounders off a wall", 15, .either, .day),
            ("throw 40 balls at a target on a wall", 15, .either, .day),
            ("do 3 sets of 10 swings, hold your finish each time", 5, .either, .day),
            ("do 20 slow pitching motions, hold your balance", 5, .either, .day),
            ("play catch with someone, 100 throws", 30, .out, .day),
            ("run 10 sprints of 90 feet, home to first", 15, .out, .day),
            ("do 10 min of arm care with a towel or a band", 10, .home, .any),
            ("do 50 quick glove-to-hand transfers", 5, .home, .any),
            ("do 30 towel drills for your pitching motion", 15, .home, .any),
            ("stretch your shoulders and hips for 10 min", 10, .home, .night),
        ]),
        t("sports", "tennis", [
            ("hit 100 balls against a wall", 15, .either, .day),
            ("do 30 forehand and 30 backhand shadow swings", 15, .either, .day),
            ("serve 50 balls at a court near you", 30, .out, .day),
            ("do 5 rounds of 30 sec split-steps and side shuffles", 5, .either, .day),
            ("bounce the ball on your racket 100 times", 5, .home, .day),
            ("do 30 serve tosses and catch every one", 5, .either, .day),
            ("hit 50 volleys against a wall", 15, .either, .day),
            ("do 3 sets of 15 lunges", 5, .home, .any),
            ("do 50 slow shadow serves, hold the trophy pose", 15, .home, .any),
            ("stretch your wrists and shoulders for 10 min", 10, .home, .night),
        ]),
        // MARK: workout
        t("workout", [
            ("do 20 pushups, 20 squats and 20 sit-ups", 15, .home, .day),
            ("walk for 15 min and leave your phone at home", 15, .out, .day),
            ("stretch on the floor for 10 min", 10, .home, .any),
            ("wall sit 3 times, 45 sec each", 5, .home, .any),
            ("hold a plank 3 times, aim for 1 min each", 5, .home, .any),
            ("do 10 min of jumping jacks and burpees, 30 sec on", 10, .home, .day),
            ("walk your stairs up and down 10 times", 5, .home, .day),
            ("do 3 sets of 10 lunges on each leg", 5, .home, .day),
            ("do 3 sets of 15 glute bridges", 5, .home, .night),
            ("do 5 min of slow breathing and stretching before bed", 5, .home, .night),
        ]),
        t("workout", "gym", [
            ("go to the gym for a 45 min session", 45, .out, .day),
            ("do 3 sets of 10 walking lunges on each leg", 15, .either, .day),
            ("do leg day at home: 4 sets of 20 squats and lunges", 15, .home, .day),
            ("do 10 min of hip mobility on the floor", 10, .home, .any),
            ("do 50 pushups in as few sets as you can", 15, .home, .any),
            ("do 3 rounds of 20 crunches and a 30 sec plank", 15, .home, .day),
            ("do 3 sets of 10 slow pike pushups", 5, .home, .any),
            ("do 4 sets of 10 split squats on each leg", 15, .home, .day),
            ("stretch your legs, back and shoulders for 10 min", 10, .home, .night),
            ("write tomorrow's workout on paper: 5 moves, sets, reps", 5, .home, .night),
        ]),
        t("workout", "running", [
            ("go for an easy 15 min run", 15, .out, .day),
            ("run 6 strides of 20 sec, walk between", 15, .out, .day),
            ("run a 2 mile route you've never run", 30, .out, .day),
            ("time a 1 mile loop and write the time down", 15, .out, .day),
            ("run 8 hill sprints of 15 sec", 15, .out, .day),
            ("do 3 sets of 20 calf raises", 5, .home, .any),
            ("balance on one leg, 1 min each side, 3 rounds", 5, .home, .any),
            ("plan 3 runs for this week on paper: days and miles", 5, .home, .any),
            ("do 3 sets of 12 single-leg glute bridges", 5, .home, .night),
            ("stretch your hips and hamstrings for 10 min", 10, .home, .night),
        ]),
        t("workout", "home workouts", [
            ("do 4 rounds: 10 pushups, 15 squats, 20 sec plank", 15, .home, .day),
            ("do 100 squats, split up however you want", 15, .home, .day),
            ("plank, side plank, plank: 30 sec each, 2 rounds", 5, .home, .any),
            ("do lunges across the room and back, 5 times", 5, .home, .day),
            ("do a pushup ladder: 1, 2, 3… up to 10", 15, .home, .day),
            ("do 3 rounds of 20 sec burpees, 40 sec rest", 5, .home, .day),
            ("do 3 sets of 12 chair dips", 5, .home, .any),
            ("wall sit 3 times, 30 sec each", 5, .home, .any),
            ("do 3 sets of 15 glute bridges, quietly", 5, .home, .night),
            ("do a slow 10 min stretch on the floor", 10, .home, .night),
        ]),
        // MARK: music (no instrument known)
        t("music", [
            ("learn to play or sing the first 8 bars of a song you like", 30, .home, .day),
            ("play or sing one full song start to finish", 5, .home, .day),
            ("pick the hardest line of one song, play or sing it 10 times", 15, .home, .day),
            ("learn the intro of one song you like, 15 min", 15, .home, .day),
            ("play or sing one scale up and down 10 times", 5, .home, .day),
            ("write 4 lines of lyrics on paper", 15, .home, .any),
            ("clap and count the rhythm of 3 songs you know", 5, .home, .any),
            ("memorize the first verse of a song in 10 min", 10, .home, .any),
            ("play one song you know all the way through, quietly", 5, .home, .night),
            ("write out the chords of one song on paper", 15, .home, .night),
        ]),
        t("music", "guitar", [
            ("learn the first 8 bars of a new song on guitar", 30, .home, .day),
            ("run 3 scales on guitar, slow then fast, 10 min", 10, .home, .day),
            ("learn one new chord and play it in a song", 15, .home, .day),
            ("practice 3 chord changes, 1 min each, count the switches", 5, .home, .day),
            ("learn the first riff of a song you like, 15 min", 15, .home, .day),
            ("practice one strumming pattern for 10 min", 10, .home, .day),
            ("tune up and play one song you know 2 times", 5, .home, .any),
            ("write a 4-chord progression and play it 10 times", 15, .home, .any),
            ("fingerpick one song you know for 10 min, quietly", 10, .home, .night),
            ("do 5 min of finger stretches and spider walks", 5, .home, .night),
        ]),
        t("music", "piano", [
            ("play 3 scales for 10 min, both hands", 10, .home, .day),
            ("learn the right hand of the first 8 bars of a song", 30, .home, .day),
            ("pick the hardest 4 bars of one piece, play them 10 times slow", 15, .home, .day),
            ("sight-read one short piece, 2 times through", 15, .home, .day),
            ("play one song you know, all the way through", 5, .home, .day),
            ("practice chord inversions in 3 keys for 10 min", 10, .home, .any),
            ("play one piece left hand alone, 5 times slow", 15, .home, .any),
            ("learn 4 new chords and play them in a loop", 15, .home, .any),
            ("play one slow song you know, very softly", 5, .home, .night),
            ("play 5 min of soft arpeggios, as quiet as you can", 5, .home, .night),
        ]),
        t("music", "singing", [
            ("warm up with 5 min of lip trills and scales", 5, .home, .day),
            ("hold 10 long, slow notes for breath control", 5, .home, .day),
            ("sing the highest line of one song you know, 10 times", 15, .home, .day),
            ("sing 3 songs you know by heart, back to back", 15, .home, .day),
            ("sing one octave scale up and down 10 times", 5, .home, .day),
            ("sing one chorus 10 times in a row", 15, .home, .day),
            ("learn the words to one song by heart", 15, .home, .any),
            ("write one verse of your own, 4 lines", 15, .home, .any),
            ("hum one song you know, softly, 2 times", 5, .home, .night),
            ("whisper the lyrics of one song until you know them", 5, .home, .night),
        ]),
        /* beats off-screen: on paper, on a table, out loud */
        t("music", "making beats", [
            ("write a 16-step drum pattern on paper: kick, snare, hats", 15, .home, .any),
            ("write 3 different beats on paper, 16 steps each", 15, .home, .any),
            ("tap one beat on a table with only 3 sounds, 5 min", 5, .home, .day),
            ("hum 3 melody ideas and write the notes down", 15, .home, .any),
            ("write an 8-note bassline for your next beat on paper", 15, .home, .any),
            ("plan your next beat on paper: 4 parts, tempo, 5 sounds", 5, .home, .any),
            ("finger drum 2 patterns on a table for 5 min", 5, .home, .day),
            ("beatbox one pattern for 5 min until it's clean", 5, .home, .day),
            ("clap the beat of 3 songs you know and write each one down", 15, .home, .any),
            ("write a 16-step hi-hat pattern on paper, 10 min", 10, .home, .night),
            ("hum one melody softly and write it down, 10 min", 10, .home, .night),
        ]),
        // MARK: art (no kind known)
        t("art", [
            ("fill one page with 10 quick sketches, 1 min each", 10, .home, .any),
            ("draw 3 things in front of you right now, 15 min", 15, .home, .any),
            ("copy one piece of art you like on paper", 30, .home, .any),
            ("go outside and draw one tree or house you see", 30, .out, .day),
            ("doodle with your other hand for 5 min", 5, .home, .any),
            ("draw the front of a card for a friend, 20 min", 20, .home, .any),
            ("draw 5 things from your kitchen, 3 min each", 15, .home, .day),
            ("draw your hand in 3 poses", 15, .home, .any),
            ("sketch your room from your bed, 15 min", 15, .home, .night),
            ("fill one page with patterns for 10 min", 10, .home, .night),
        ]),
        t("art", "drawing", [
            ("draw your hand in 3 different poses", 15, .home, .any),
            ("fill one page with 10 eyes, noses or mouths", 15, .home, .any),
            ("draw one cartoon character from memory, 3 poses", 30, .home, .any),
            ("shade a sphere, a cube and a cone, 15 min", 15, .home, .any),
            ("draw your shoe as exactly as you can, 15 min", 15, .home, .any),
            ("draw a 4-panel comic", 30, .home, .any),
            ("draw one room in your house in 2-point perspective", 30, .home, .day),
            ("draw one face from 3 angles", 15, .home, .any),
            ("do 10 gesture sketches from memory, 1 min each", 10, .home, .night),
            ("draw the same cup 3 times: 5 min, 2 min, 30 sec", 8, .home, .night),
        ]),
        t("art", "painting", [
            ("paint one small flower using just 1 color", 15, .home, .day),
            ("mix 10 colors and make a swatch page", 15, .home, .any),
            ("paint the view out your window, 30 min", 30, .home, .day),
            ("paint one small sky or sunset, 30 min", 30, .home, .day),
            ("paint a 10 min landscape from memory on a small card", 10, .home, .any),
            ("fill one sheet with 20 different brush strokes", 15, .home, .any),
            ("paint 3 tiny sunsets on one scrap of paper", 5, .home, .any),
            ("paint one cup or bowl from your kitchen, 30 min", 30, .home, .day),
            ("sketch your next painting on paper, 10 min", 10, .home, .night),
            ("do 5 tiny value studies in grey, 2 min each", 10, .home, .night),
        ]),
        /* photography off-screen: seeing and planning shots, no camera */
        t("art", "photography", [
            ("sketch 5 photo ideas on paper: subject, light, angle", 15, .home, .any),
            ("walk outside for 15 min and spot 5 shots you'd take", 15, .out, .day),
            ("frame 10 shots around your house with your fingers", 5, .home, .day),
            ("write an 8-shot list for your next photo walk", 5, .home, .any),
            ("set up one still life with 3 objects by a window", 15, .home, .day),
            ("find the 5 spots at home with the best window light", 5, .home, .day),
            ("draw 3 photo layouts using the rule of thirds", 15, .home, .any),
            ("sit outside for 10 min and notice how the light changes", 10, .out, .day),
            ("plan one photo shoot on paper: place, time, 6 shots", 5, .home, .night),
            ("list 10 things at home that would make a good photo", 5, .home, .night),
        ]),
        // MARK: reading ({book} = the book they named, or "a book" / "a fantasy book")
        t("reading", [
            ("read 10 pages of {book}", 15, .home, .any),
            ("read one chapter of {book}", 15, .home, .any),
            ("read 30 pages of {book}", 30, .home, .any),
            ("read {book} for 15 min without stopping", 15, .home, .any),
            ("read 5 pages of {book} out loud", 5, .home, .day),
            ("take {book} outside and read 20 pages", 30, .out, .day),
            ("read 2 chapters of {book} in one sitting", 30, .home, .day),
            ("read 5 pages of {book}, then write 1 line about it", 5, .home, .any),
            ("read {book} in bed for 10 min", 10, .home, .night),
            ("read 1 chapter of {book}, then write a 3-line summary", 15, .home, .night),
        ]),
        // MARK: gaming (only off-screen: cards, board games, making games)
        t("gaming", [
            ("play uno or a card game with someone at home for 15 min", 15, .home, .any),
            ("sketch a map for a game you'd make, 10 min", 10, .home, .any),
            ("build a mini course out of lego or cardboard, 20 min", 20, .home, .day),
            ("play 3 games of chess or checkers with someone at home", 30, .home, .any),
            ("draw a maze on paper and have someone solve it, 10 min", 10, .home, .any),
            ("write the rules for a board game you'd make, 10 min", 10, .home, .any),
            ("draw 5 characters for a game you'd make", 15, .home, .any),
            ("learn one card trick and do it 10 times", 15, .home, .any),
            ("make a 20-square board game on paper and play it once", 30, .home, .day),
            ("play cup toss or paper ball hoops to 21 with someone", 15, .home, .day),
            ("build a house of cards 2 stories tall", 15, .home, .any),
            ("play 3 games of solitaire with real cards", 15, .home, .night),
        ]),
        // MARK: making videos (off-screen: plan, write, practice out loud)
        t("videos", [
            ("write 3 ideas for your next video on paper", 5, .home, .any),
            ("act out the first 15 sec of your next video, 3 times", 5, .home, .day),
            ("write 5 versions of the first line of your next video", 5, .home, .any),
            ("plan your next video shot by shot on paper, 6 shots", 15, .home, .any),
            ("sketch 3 thumbnails for your next video on paper", 15, .home, .any),
            ("walk outside for 15 min and sketch 5 shots you'd get", 15, .out, .day),
            ("write a 10-sec intro and say it out loud 5 times", 5, .home, .day),
            ("say the hook of your next video out loud, 10 times", 5, .home, .day),
            ("write a script for a 30-sec video", 15, .home, .night),
            ("write 10 hook ideas for videos in a notebook", 15, .home, .night),
        ]),
        t("videos", "filming", [
            ("storyboard a 6-shot video on paper", 15, .home, .any),
            ("sketch one object from 10 different angles on paper", 15, .home, .any),
            ("walk outside for 15 min and find 5 spots to shoot", 15, .out, .day),
            ("plan one transition on paper: 2 shots and the cut", 5, .home, .any),
            ("write an 8-shot list for a 30-sec video", 5, .home, .any),
            ("say the lines for your next video in a mirror, 3 times", 5, .home, .day),
            ("find the 3 best-lit spots in your house, 10 min", 10, .home, .day),
            ("act out the first scene of your next video, 3 times", 5, .home, .day),
            ("sketch how one lamp would light a shot, 3 angles", 5, .home, .night),
            ("draw a 4-box storyboard for your next video's intro", 15, .home, .night),
        ]),
        t("videos", "editing", [
            ("plan your next edit on paper: 8 cuts in order", 15, .home, .night),
            ("sketch 3 title designs for your next video on paper", 15, .home, .night),
            ("write where each cut goes in a 30-sec video, on paper", 15, .home, .any),
            ("clap along to one song and mark 10 cut points on paper", 15, .home, .any),
            ("write 3 color looks for your next video: name and mood", 5, .home, .any),
            ("storyboard a 15-sec video in 6 boxes", 15, .home, .any),
            ("write the captions for a 30-sec video on paper", 15, .home, .any),
            ("plan a 10-sec intro on paper: 4 shots and 1 title", 5, .home, .any),
            ("write a 60-sec story, then cut it to 30 sec on paper", 15, .home, .any),
            ("plan 3 sound effects for your next edit on paper", 5, .home, .any),
        ]),
        // MARK: cooking
        t("cooking", [
            ("make a snack out of 3 things from the fridge", 15, .home, .any),
            ("make one breakfast from what's in your kitchen, 15 min", 15, .home, .day),
            ("make one sauce from scratch: salsa, pesto or dressing", 15, .home, .day),
            ("bake one batch of cookies or brownies", 30, .home, .day),
            ("make a smoothie with 3 fruits you've got", 5, .home, .day),
            ("make one takeout-style dish at home: fried rice or tacos", 30, .home, .day),
            ("make 10 pancakes from scratch for everyone at home", 30, .home, .day),
            ("make one grilled cheese and get it perfectly golden", 15, .home, .any),
            ("make tomorrow's breakfast tonight, 10 min", 10, .home, .night),
            ("make overnight oats for tomorrow, 5 min", 5, .home, .night),
            ("make a cup of tea and drink it slowly, 5 min", 5, .home, .night),
        ]),
        // MARK: outside
        t("outside", [
            ("walk for 15 min and leave your phone at home", 15, .out, .day),
            ("sit outside for 10 min with no headphones", 10, .out, .day),
            ("take a 20 min walk down a street you've never been on", 20, .out, .day),
            ("find 3 birds or bugs you can name, 15 min", 15, .out, .day),
            ("walk around the block 3 times", 15, .out, .day),
            ("sit outside for 15 min and watch the sky change", 15, .out, .day),
            ("step outside for 5 min of fresh air", 5, .out, .day),
            ("collect 5 different leaves and name the trees", 15, .out, .day),
            ("walk to the nearest park and back, 30 min", 30, .out, .day),
            ("open your window and find 3 stars", 5, .home, .night),
            ("stand by an open window for 5 min and name 5 sounds", 5, .home, .night),
        ]),
        // MARK: friends (in person, never a text or a call)
        t("friends", [
            ("knock on a friend's door and go for a 20 min walk", 20, .out, .day),
            ("go to a friend's house for 1 hour", 60, .out, .day),
            ("play catch at the park with a friend for 30 min", 30, .out, .day),
            ("play 3 rounds of cards with someone at home", 30, .home, .any),
            ("ask someone at home about their day for 5 min", 5, .home, .any),
            ("teach someone at home one card trick", 15, .home, .any),
            ("cook one snack with someone at home", 15, .home, .any),
            ("make up a 5-move handshake with someone at home", 5, .home, .day),
            ("write a 5-line note to a friend you miss", 15, .home, .night),
            ("plan one weekend hangout on paper: who, where, when", 5, .home, .night),
        ]),
        // MARK: building stuff (nothing known about what)
        t("building", [
            ("sketch one machine you'd build and label 5 parts", 15, .home, .any),
            ("build a 5-step chain reaction out of stuff in your room", 30, .home, .day),
            ("take apart one old pen or toy and see how it works", 30, .home, .day),
            ("build a stand out of one piece of cardboard", 30, .home, .day),
            ("fold 3 paper airplanes and see which flies farthest", 15, .home, .day),
            ("build a marble run out of 5 paper towel tubes", 30, .home, .day),
            ("build a paper bridge that holds 10 coins", 15, .home, .any),
            ("build a card tower 3 stories tall", 15, .home, .any),
            ("plan one build on paper in 3 steps", 5, .home, .night),
            ("draw a blueprint for a treehouse, 15 min", 15, .home, .night),
        ]),
        /* {project} = what they said they're building; unknown → these never show */
        /* coding off-screen: on paper or a whiteboard */
        t("building", "coding", [
            ("sketch the next screen of {project} on paper, 10 min", 10, .home, .any),
            ("draw how {project} works: 5 boxes and arrows", 15, .home, .any),
            ("write one function for {project} on paper, 15 min", 15, .home, .any),
            ("list 3 bugs to fix in {project} on paper", 5, .home, .any),
            ("sketch 3 screens of an app you'd make, on paper", 15, .home, .any),
            ("write fizzbuzz on paper from memory, 15 min", 15, .home, .any),
            ("write a function on paper that adds up 10 numbers", 15, .home, .any),
            ("write 10 steps a robot needs to make a sandwich", 10, .home, .any),
            ("explain how a loop works to someone at home, 5 min", 5, .home, .day),
            ("draw a flowchart for a guessing game, 10 boxes", 15, .home, .night),
            ("write the next 3 features for {project} on paper", 5, .home, .night),
        ]),
        t("building", "lego/models", [
            ("build with lego for 15 min, no instructions", 15, .home, .any),
            ("build one small thing from loose pieces, 30 min", 30, .home, .any),
            ("build a lego house with 4 walls and a roof", 30, .home, .any),
            ("build a lego car and roll it 10 feet", 15, .home, .any),
            ("build a tiny version of your room in 30 min", 30, .home, .any),
            ("build a car from loose pieces in 20 min", 20, .home, .any),
            ("build a lego animal in exactly 5 min", 5, .home, .any),
            ("build a lego tower 30 bricks tall that stands", 15, .home, .any),
            ("build a lego marble course with 3 turns", 30, .home, .day),
            ("sketch your next build on paper, 10 min", 10, .home, .night),
        ]),
        // MARK: their why
        why("better grades", [
            ("pick 1 class and review it for 10 min", 10, .home, .any),
            ("write 10 facts you remember from 1 class, 10 min", 10, .home, .any),
            ("make 10 flash cards for 1 class", 15, .home, .any),
            ("study 1 class for 25 min, phone in another room", 25, .home, .any),
            ("write 10 quiz questions for 1 class and answer them", 15, .home, .any),
            ("explain 1 thing from class out loud in 2 min", 2, .home, .any),
            ("write down what you need to do for school this week, on 1 page", 5, .home, .any),
            ("do 5 practice problems from your hardest class", 15, .home, .any),
            ("read 5 pages of a textbook and write 3 notes", 15, .home, .any),
            ("say 10 facts from 1 class out loud before bed", 5, .home, .night),
        ]),
        /* {thing} = their own thing (basketball, guitar…); no thing known →
           these never show */
        why("get better at my thing", [
            ("practice {thing} for 15 min", 15, .either, .day),
            ("practice {thing} for 20 min with no breaks", 20, .either, .day),
            ("pick the hardest part of {thing}, practice it 15 min", 15, .either, .day),
            ("pick 1 {thing} drill and do it 10 times in a row", 15, .either, .any),
            ("do a slow 5 min {thing} warm-up", 5, .either, .any),
            ("practice {thing} for 10 min before dinner", 10, .either, .day),
            ("teach someone at home the basics of {thing}, 5 min", 5, .home, .any),
            ("write down 3 {thing} goals for this month", 5, .home, .any),
            ("plan tomorrow's {thing} practice: 3 parts, 10 min each", 5, .home, .night),
            ("write one {thing} win from this week and 1 fix", 5, .home, .night),
        ]),
        why("sleep more", [
            ("phone across the room, lights off in 10 min", 10, .home, .night),
            ("read 10 pages of a paper book in bed", 15, .home, .night),
            ("set 1 alarm for tomorrow, then plug in across the room", 5, .home, .night),
            ("do 5 min of slow breathing: 4 in, 6 out", 5, .home, .night),
            ("write 3 things on your mind on paper, then sleep", 5, .home, .night),
            ("take a 10 min warm shower and get into bed", 10, .home, .night),
            ("do 5 min of slow stretching in bed", 5, .home, .night),
            ("dim the lights and lie still for 10 min", 10, .home, .night),
            ("go outside for 15 min of daylight so tonight's easier", 15, .out, .day),
            ("pick a bedtime and be in bed 15 min before it", 5, .home, .any),
        ]),
        why("more time with people", [
            ("ask someone at home how their day was, 5 min", 5, .home, .any),
            ("play 3 rounds of cards with someone at home", 30, .home, .any),
            ("eat your next meal with someone at home, no phones, 30 min", 30, .home, .day),
            ("teach someone at home one card trick", 15, .home, .any),
            ("go for a 15 min walk with someone at home", 15, .out, .day),
            ("cook one snack with someone at home", 15, .home, .any),
            ("knock on a friend's door and hang out for 30 min", 30, .out, .day),
            ("play one board game with someone at home", 30, .home, .any),
            ("help make the next meal at home for 20 min", 20, .home, .day),
            ("write a 5-line thank-you note to someone at home", 15, .home, .night),
        ]),
        /* {project} could be an app: every one of these is off-screen */
        why("build something", [
            ("sketch one small piece of {project} on paper, 15 min", 15, .home, .any),
            ("write the next 3 steps for {project} on paper", 5, .home, .any),
            ("sketch the next part of {project}, 10 min", 10, .home, .any),
            ("write a 1-page plan to finish {project}, 30 min", 30, .home, .any),
            ("write 3 ways to make {project} better, on paper", 5, .home, .any),
            ("spend 25 min planning {project} on paper", 25, .home, .any),
            ("draw {project} finished, on one page", 15, .home, .any),
            ("tell one person at home about {project} for 5 min", 5, .home, .day),
            ("write one page about who {project} is for", 15, .home, .night),
            ("plan tomorrow's step for {project}, 5 min", 5, .home, .night),
        ]),
        why("just feel better", [
            ("go for a 10 min walk outside", 10, .out, .day),
            ("sit outside in the sun for 10 min", 10, .out, .day),
            ("stretch slowly on the floor for 5 min", 5, .home, .any),
            ("open the window and take 10 slow breaths", 5, .home, .any),
            ("lie on the floor for 5 min and do nothing", 5, .home, .any),
            ("drink a full glass of water, then stretch for 5 min", 5, .home, .any),
            ("take a 10 min shower and change your clothes", 10, .home, .any),
            ("doodle on paper for 10 min, no goal", 10, .home, .any),
            ("do 20 jumping jacks, then 10 slow breaths", 5, .home, .day),
            ("do 5 min of slow breathing: 4 in, 6 out", 5, .home, .night),
            ("write down 3 good things from today", 5, .home, .night),
        ]),
    ].joined())

    // MARK: picking

    /// set by Rilo: they're in a calendar event right now (so only 5-min ideas)
    nonisolated(unsafe) static var busyNow = false

    /// is this idea one of theirs? (a tile + its details, or their why)
    static func isTheirs(_ i: Idea, _ a: About) -> Bool {
        if i.tile == "why" { return i.detail.map { a.whys.contains($0) } ?? false }
        guard a.tiles.contains(i.tile) else { return false }
        let d = a.details[i.tile] ?? []
        if let detail = i.detail {
            /* videos "both" covers filming and editing */
            if !(d.contains(detail) || (i.tile == "videos" && d.contains("both"))) { return false }
        }
        if i.needsHome && !d.contains(AboutModel.HOME_PRACTICE) { return false }
        return true
    }

    /// 9pm–6am: quiet, at home
    static func isNight(_ date: Date) -> Bool {
        let h = Calendar.current.component(.hour, from: date)
        return h >= 21 || h < 6
    }

    static func fits(_ i: Idea, night: Bool) -> Bool {
        night ? (i.place == .home && i.when != .day) : i.when != .night
    }

    /// Every idea they could be shown right now, best first: theirs only,
    /// fits the time of day (and only 5-min ones while they're in a calendar
    /// event, if there are any), not one they 👎'd in the last 7 days, not
    /// the last one they saw, 👍'd ones first. The rest of the order turns
    /// over each hour so it isn't always the same one.
    static func ranked(_ a: About, now: Date = Date(), busy: Bool? = nil) -> [Idea] {
        let night = isNight(now)
        /* what Rilo knows about THEM (their position, what they're working
           on, their language) comes first; the bank's ideas after */
        let mine = known(a).filter { fits($0, night: night) }
        let mineTexts = Set(mine.map(\.text))
        var pool = mine + ALL.filter { isTheirs($0, a) && fits($0, night: night) }.compactMap { filled($0, a) }
        /* they told Rilo their thing (basketball, guitar, coding): the
           ideas made for it, not the general ones for the tile */
        let specific = pool.filter { $0.detail != nil && $0.tile != "why" }
        if specific.count >= 3 {
            let told = Set(specific.map(\.tile))
            pool.removeAll { $0.detail == nil && told.contains($0.tile) }
        }
        if busy ?? busyNow {
            let quick = pool.filter { $0.minutes <= 5 }
            if !quick.isEmpty { pool = quick }
        }
        let nowMs = now.timeIntervalSince1970 * 1000
        let fresh = pool.filter { !SuggestFeedback.hiddenUntilLater($0.text, now: nowMs) }
        pool = fresh.isEmpty ? pool : fresh
        if pool.count > 1, let last = SuggestFeedback.lastShown { pool.removeAll { $0.text == last } }
        var seen = Set<String>()
        pool = pool.filter { seen.insert($0.text).inserted }
        let hour = Int(now.timeIntervalSince1970 / 3600)
        return pool.sorted { x, y in
            let sx = SuggestFeedback.score(x.text), sy = SuggestFeedback.score(y.text)
            if sx != sy { return sx > sy }
            let kx = mineTexts.contains(x.text), ky = mineTexts.contains(y.text)
            if kx != ky { return kx }
            return mix(x.text, hour) < mix(y.text, hour)
        }
    }

    /// {thing} / {project} filled with THEIR words, or the idea is dropped
    /// (an idea has to make sense on its own: never "practice your thing")
    static func filled(_ i: Idea, _ a: About) -> Idea? {
        var t = i.text
        if t.contains("{thing}") {
            guard let thing = things(a).first else { return nil }
            t = t.replacingOccurrences(of: "{thing}", with: thing)
        }
        if t.contains("{project}") {
            guard let p = project(a) else { return nil }
            t = t.replacingOccurrences(of: "{project}", with: p)
        }
        if t.contains("{book}") { t = t.replacingOccurrences(of: "{book}", with: book(a)) }
        return t == i.text ? i : Idea(text: t, minutes: i.minutes, place: i.place, when: i.when, tile: i.tile, detail: i.detail, needsHome: i.needsHome)
    }

    /// screen hobbies: never "practice gaming for 15 min"
    static let SCREEN_THINGS: Set<String> = ["gaming", "making videos", "filming", "editing", "coding",
                                             "photography", "making beats", "building stuff"]

    /// skills you can practice, drill and warm up for. {thing} is only ever
    /// one of these ("do 20 min of friends", "practice outside" and "1
    /// lego/models drill" don't make sense), and never a screen one
    static let PRACTICABLE: Set<String> = [
        "basketball", "soccer", "football", "golf", "baseball", "softball", "tennis", "volleyball", "hockey",
        "lacrosse", "wrestling", "boxing", "karate", "track", "skating", "swimming", "running", "dancing",
        "guitar", "piano", "drums", "violin", "singing", "drawing", "painting", "writing", "chess",
    ]

    /// what {thing} can be: a practicable hobby they picked or typed (so
    /// "not really" or "i don't have any" never becomes "practice not
    /// really")
    static func things(_ a: About) -> [String] {
        AboutModel.hobbies(a).filter { PRACTICABLE.contains($0) && !SCREEN_THINGS.contains($0) }
    }

    /// ideas that need nothing (a typed hobby Rilo has no ideas for yet):
    /// the "just feel better" ones that fit the time of day
    static func general(now: Date = Date()) -> [Idea] {
        let night = isNight(now)
        let hour = Int(now.timeIntervalSince1970 / 3600)
        return ALL.filter { $0.tile == "why" && $0.detail == "just feel better" && fits($0, night: night) }
            .sorted { mix($0.text, hour) < mix($1.text, hour) }
    }

    /// what they're building, in their words ("your soccer app"): only from
    /// what they said ("building …"), else nil
    static func project(_ a: About) -> String? {
        if let f = a.facts.first(where: { $0.hasPrefix("building ") }) {
            var p = String(f.dropFirst(9)).trimmingCharacters(in: .whitespaces)
            for art in ["a ", "an ", "my ", "the "] where p.hasPrefix(art) { p = String(p.dropFirst(art.count)) }
            /* "nothing right now" / "not really" isn't a project */
            if Listen.isNonAnswer(p) || JS.test("\\b(?:not|nothing|no|none|don'?t)\\b", p) { return nil }
            return p.isEmpty ? nil : "your \(p)"
        }
        /* (coding alone doesn't mean they're building an app: never assume) */
        return nil
    }

    /// the book they named ("reading: holes"), else the kind they said they
    /// read ("reads fantasy" → "a fantasy book"), else just "a book" (never
    /// "the book you're on": they may not be reading one)
    static func book(_ a: About) -> String {
        for f in a.facts where f.hasPrefix("reading: ") && !a.forgotten.contains(f) {
            let title = String(f.dropFirst(9)).trimmingCharacters(in: .whitespaces)
            if !title.isEmpty, title.count <= 30, !Listen.isNonAnswer(title),
               !JS.test("\\b(?:not|nothing|no|none|don'?t)\\b", title) { return title }
        }
        let kinds = ["fantasy": "a fantasy book", "mystery": "a mystery book",
                     "true stories": "a true story", "comics": "a comic"]
        for f in a.facts where f.hasPrefix("reads ") {
            if let b = kinds[String(f.dropFirst(6))] { return b }
        }
        return "a book"
    }

    /// their position → one drill made for it ("basketball position: guard")
    static let POSITION: [String: Row] = [
        "basketball guard": ("do 50 crossovers and 50 between-the-legs, each hand", 15, .either, .day),
        "basketball forward": ("do 30 jab steps into a shot fake, both sides", 15, .either, .day),
        "basketball center": ("do 3 sets of 10 drop steps and pivots", 15, .either, .day),
        "soccer goalie": ("catch 50 balls off a wall bounce with goalie hands", 15, .either, .day),
        "soccer defense": ("do 20 backpedal-and-turn reps, 10 yards each", 15, .out, .day),
        "soccer midfield": ("do 50 one-touch passes off a wall, both feet", 15, .either, .day),
        "soccer striker": ("take 30 shots at a target on a wall, both feet", 15, .either, .day),
        "football quarterback": ("throw 40 passes at a target on a wall", 15, .either, .day),
        "football receiver": ("catch 50 balls off a wall, hands only", 15, .either, .day),
        "football line": ("do 3 sets of 10 get-offs from your stance", 5, .either, .day),
        "football defense": ("do 20 backpedal-and-break reps, 5 yards each", 15, .out, .day),
        "baseball pitcher": ("do 30 towel drills for your pitching motion", 15, .either, .any),
        "baseball catcher": ("block 30 balls bounced off a wall", 15, .either, .day),
        "baseball infield": ("field 50 grounders off a wall, quick release", 15, .either, .day),
        "baseball outfield": ("do 20 drop steps and sprint 10 yards back", 15, .out, .day),
    ]

    /// Ideas from what they told Rilo in the chat and check-ins, in their
    /// words: "working on in basketball: my free throws" → "practice your
    /// free throws for 15 min", their position's drill, their coding
    /// language. Only the ones that still match a tile they have.
    static func known(_ a: About) -> [Idea] {
        var out: [Idea] = []
        func add(_ r: Row, _ tile: String, _ detail: String?) {
            out.append(Idea(text: r.0, minutes: r.1, place: r.2, when: r.3, tile: tile, detail: detail))
        }
        let sports = a.tiles.contains("sports") ? (a.details["sports"] ?? []) : []
        for f in a.facts where !a.forgotten.contains(f) {
            if f.hasPrefix("working on in "), let colon = f.firstIndex(of: ":") {
                let sport = String(f[f.index(f.startIndex, offsetBy: 14)..<colon])
                var what = f[f.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                for (mine, yours) in [("my ", "your "), ("i ", "")] where what.hasPrefix(mine) {
                    what = yours + what.dropFirst(mine.count)
                }
                guard sports.contains(sport), !what.isEmpty, what.count <= 40 else { continue }
                if !what.hasPrefix("your ") && !what.hasPrefix("the ") { what = "your " + what }
                /* "i don't know" / "nothing really" isn't a skill */
                if Listen.isNonAnswer(what) || JS.test("\\b(?:not|nothing|don'?t|no)\\b", what) { continue }
                add(("practice \(what) for 15 min", 15, .either, .day), "sports", sport)
                add(("do 10 slow, perfect reps of \(what)", 5, .either, .any), "sports", sport)
            } else if let r = f.range(of: " position: ") {
                let sport = String(f[..<r.lowerBound]), pos = String(f[r.upperBound...])
                if sports.contains(sport), let row = POSITION["\(sport) \(pos)"] { add(row, "sports", sport) }
            } else if f.hasPrefix("codes in "), (a.details["building"] ?? []).contains("coding") {
                let lang = String(f.dropFirst(9))
                guard lang != "something else", lang.count <= 14, let p = project(a) else { continue }
                /* off-screen, like every idea */
                add(("write one \(lang) function for \(p) on paper, 15 min", 15, .home, .any), "building", "coding")
            }
        }
        return out
    }

    /// a steady shuffle: same order within the hour
    private static func mix(_ s: String, _ seed: Int) -> UInt64 {
        var h: UInt64 = 1469598103934665603 &+ UInt64(bitPattern: Int64(seed))
        for b in s.utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
        return h
    }
}
