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
    /// about how long: 5, 15 or 30 (30 = "30+")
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
       - nothing on a screen: no video games, phone, tv, youtube, apps,
         "level", "speedrun". (making things is fine: filming, editing,
         coding, beats are what they picked to do)
       - every idea = a specific action + a specific thing + an amount or a
         time ("shoot 50 free throws in your driveway"), never "work on your
         skills?" / "read something?" / "try something new?"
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
            ("stretch your hamstrings and hips for 10 min", 15, .home, .any),
            ("do 5 sets of 20 calf raises on a stair", 5, .home, .any),
            ("go for a 15 min jog around your block", 15, .out, .day),
            ("do 4 rounds of 30 sec high knees, 30 sec rest", 5, .home, .day),
            ("do 3 sets of 20 sit-ups", 5, .home, .any),
            ("balance on one leg, 1 min each side, 3 rounds", 5, .home, .night),
            ("do 10 min of slow stretching on the floor before bed", 15, .home, .night),
        ]),
        t("sports", "basketball", [
            ("practice your crossover for 10 min, 50 each hand", 15, .either, .day),
            ("do 3 sets of 1 min stationary dribbling, each hand", 5, .either, .day),
            ("make 50 layups at the park court, 25 each hand", 30, .out, .day),
            ("shoot 100 shots at the park court, 20 from 5 spots", 30, .out, .day),
            ("do 5 sets of defensive slides across the room", 5, .home, .day),
            ("do 3 sets of 15 jump squats for your vertical", 5, .home, .day),
            ("dribble 2 balls at once for 5 min", 5, .either, .day),
            ("do 50 ball wraps around your waist, both ways", 5, .home, .any),
            ("lie on your back and shoot 100 form flicks at the ceiling", 5, .home, .any),
            ("visualize 20 free throws, eyes closed, before bed", 5, .home, .night),
            ("stretch your hips and ankles for 10 min", 15, .home, .night),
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
            ("juggle the ball for 10 min and beat your record", 15, .either, .day),
            ("do 50 weak-foot passes against a wall", 15, .either, .day),
            ("take 30 shots at the park goal, 15 with each foot", 30, .out, .day),
            ("dribble through 6 shoes set up as cones, 10 times", 15, .either, .day),
            ("run 10 sprints of 30 yards, walk back between", 15, .out, .day),
            ("do 3 rounds of 30 sec toe taps on the ball", 5, .home, .day),
            ("do 100 inside-foot touches, side to side", 5, .home, .any),
            ("trap 20 passes off a wall with each foot", 15, .either, .day),
            ("roll the ball under your sole 50 times each foot", 5, .home, .any),
            ("do 3 sets of 10 single-leg squats on each leg", 5, .home, .any),
            ("stretch your hamstrings and hips for 10 min", 15, .home, .night),
        ]),
        t("sports", "football", [
            ("throw the ball at a wall and catch it 50 times", 15, .either, .day),
            ("run 5 routes, 4 times each, at the park", 30, .out, .day),
            ("do 3 rounds of ladder footwork on chalk lines", 15, .out, .day),
            ("do 50 pushups in as few sets as you can", 15, .home, .any),
            ("practice your stance and first step, 20 reps", 5, .either, .day),
            ("draw 3 plays from your playbook on paper", 15, .home, .any),
            ("do 10 sprints of 20 yards out of your stance", 15, .out, .day),
            ("do 3 sets of 20 squats and 10 jump squats", 5, .home, .day),
            ("jog 5 min with the ball tucked, switch hands every 30 sec", 5, .out, .day),
            ("hold a plank 3 times, 1 min each", 5, .home, .night),
            ("do 10 min of core: crunches, leg raises, side planks", 15, .home, .night),
        ]),
        t("sports", "golf", [
            ("putt 50 balls into a cup on the carpet", 15, .home, .any),
            ("chip 30 balls into a bucket in the yard", 15, .home, .day),
            ("take 50 slow practice swings, focus on tempo", 15, .either, .day),
            ("hit 30 wedge shots at the park field", 30, .out, .day),
            ("hold your finish for 10 sec, 20 times", 5, .home, .any),
            ("make 10 putts in a row from 3 feet", 15, .home, .any),
            ("set up to the ball 20 times, check grip and stance", 5, .home, .any),
            ("hit 20 half swings with a towel under your arms", 15, .either, .day),
            ("putt 20 balls to a coin 10 feet away", 15, .home, .any),
            ("do 3 sets of 15 hip turns with a club on your shoulders", 5, .home, .night),
            ("stretch your shoulders and back for 10 min", 15, .home, .night),
        ]),
        t("sports", "baseball", [
            ("take 100 dry swings, focus on your load", 15, .either, .day),
            ("field 50 grounders off a wall", 15, .either, .day),
            ("throw 40 balls at a target on a wall", 15, .either, .day),
            ("hit 50 balls off a tee in the yard", 15, .home, .day),
            ("do 20 slow pitching motions, hold your balance", 5, .either, .day),
            ("play catch at the park, 100 throws", 30, .out, .day),
            ("run 10 sprints of 90 feet, home to first", 15, .out, .day),
            ("do 10 min of arm care with a towel or a band", 15, .home, .any),
            ("do 50 quick glove-to-hand transfers", 5, .home, .any),
            ("do 30 towel drills for your pitching motion", 15, .home, .any),
            ("stretch your shoulders and hips for 10 min", 15, .home, .night),
        ]),
        t("sports", "tennis", [
            ("hit 100 balls against a wall", 15, .either, .day),
            ("do 30 forehand and 30 backhand shadow swings", 15, .either, .day),
            ("serve 50 balls at the park courts", 30, .out, .day),
            ("do 5 rounds of 30 sec split-steps and side shuffles", 5, .either, .day),
            ("bounce the ball on your racket 100 times", 5, .home, .day),
            ("do 30 serve tosses and catch every one", 5, .either, .day),
            ("hit 50 volleys against a wall", 15, .either, .day),
            ("do 3 sets of 15 lunges", 5, .home, .any),
            ("do 50 slow shadow serves, hold the trophy pose", 15, .home, .any),
            ("stretch your wrists and shoulders for 10 min", 15, .home, .night),
        ]),
        // MARK: workout
        t("workout", [
            ("do 20 pushups, 20 squats and 20 sit-ups", 15, .home, .day),
            ("walk for 15 min and leave your phone at home", 15, .out, .day),
            ("stretch on the floor for 10 min", 15, .home, .any),
            ("wall sit 3 times, 45 sec each", 5, .home, .any),
            ("hold a plank 3 times, aim for 1 min each", 5, .home, .any),
            ("do 10 min of jumping jacks and burpees, 30 sec on", 15, .home, .day),
            ("walk your stairs up and down 10 times", 5, .home, .day),
            ("do 3 sets of 10 lunges on each leg", 5, .home, .day),
            ("do 3 sets of 15 glute bridges", 5, .home, .night),
            ("do 5 min of slow breathing and stretching before bed", 5, .home, .night),
        ]),
        t("workout", "gym", [
            ("go to the gym for a 45 min session", 30, .out, .day),
            ("do 3 sets of 10 of an exercise you've never done", 15, .either, .day),
            ("do leg day at home: 4 sets of 20 squats and lunges", 15, .home, .day),
            ("do 10 min of hip mobility on the floor", 15, .home, .any),
            ("do 50 pushups in as few sets as you can", 15, .home, .any),
            ("do 3 rounds of 20 crunches and a 30 sec plank", 15, .home, .day),
            ("do 3 sets of 10 slow pike pushups", 5, .home, .any),
            ("do 4 sets of 10 split squats on each leg", 15, .home, .day),
            ("foam roll or stretch today's muscles for 10 min", 15, .home, .night),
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
            ("stretch your hips and hamstrings for 10 min", 15, .home, .night),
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
            ("do a slow 10 min stretch on the floor", 15, .home, .night),
        ]),
        // MARK: music (no instrument known)
        t("music", [
            ("learn the first 8 bars of a song you like", 30, .home, .day),
            ("play or sing one full song start to finish", 5, .home, .day),
            ("play the part you always mess up 10 times, slow", 15, .home, .day),
            ("learn the intro of the song on repeat, 15 min", 15, .home, .day),
            ("practice your scales for 10 min", 15, .home, .day),
            ("write 4 lines of lyrics on paper", 15, .home, .any),
            ("clap and count the rhythm of 3 songs you know", 5, .home, .any),
            ("memorize the first verse of a song in 10 min", 15, .home, .any),
            ("play one song you know all the way through, quietly", 5, .home, .night),
            ("write out the chords of one song on paper", 15, .home, .night),
        ]),
        t("music", "guitar", [
            ("learn the first 8 bars of a new song on guitar", 30, .home, .day),
            ("run 3 scales on guitar, slow then fast, 10 min", 15, .home, .day),
            ("learn one new chord and play it in a song", 15, .home, .day),
            ("practice 3 chord changes, 1 min each, count the switches", 15, .home, .day),
            ("learn the first riff of a song you like, 15 min", 15, .home, .day),
            ("practice one strumming pattern for 10 min", 15, .home, .day),
            ("tune up and play your favorite song 2 times", 5, .home, .any),
            ("write a 4-chord progression and play it 10 times", 15, .home, .any),
            ("fingerpick one song you know, quietly", 15, .home, .night),
            ("do 5 min of finger stretches and spider walks", 5, .home, .night),
        ]),
        t("music", "piano", [
            ("run your scales for 10 min, both hands", 15, .home, .day),
            ("learn the right hand of the first 8 bars of a song", 30, .home, .day),
            ("practice the hardest 4 bars 10 times, slow", 15, .home, .day),
            ("sight-read one short piece, 2 times through", 15, .home, .day),
            ("play one song you know, all the way through", 5, .home, .day),
            ("practice chord inversions in 3 keys for 10 min", 15, .home, .any),
            ("practice the left hand alone, 5 times slow", 15, .home, .any),
            ("learn 4 new chords and play them in a loop", 15, .home, .any),
            ("play one slow song with headphones on", 15, .home, .night),
            ("play 5 min of soft arpeggios with headphones on", 5, .home, .night),
        ]),
        t("music", "singing", [
            ("warm up with 5 min of lip trills and scales", 5, .home, .day),
            ("hold 10 long, slow notes for breath control", 5, .home, .day),
            ("practice the high part you always skip, 10 times", 15, .home, .day),
            ("sing 3 songs you know by heart, back to back", 15, .home, .day),
            ("sing one octave scale up and down 10 times", 5, .home, .day),
            ("sing one chorus 10 times in a row", 15, .home, .day),
            ("learn the words to one song by heart", 15, .home, .any),
            ("write one verse of your own, 4 lines", 15, .home, .any),
            ("hum one song you're learning, softly, 2 times", 5, .home, .night),
            ("whisper the lyrics of one song until you know them", 5, .home, .night),
        ]),
        t("music", "making beats", [
            ("make a 4-bar drum loop from scratch", 15, .home, .any),
            ("finish the beat you started last time, 30 min", 30, .home, .any),
            ("make a drum pattern with only 3 sounds", 15, .home, .any),
            ("write your next drum pattern on paper, 16 steps", 15, .home, .any),
            ("hum 3 melody ideas and write the notes down", 15, .home, .any),
            ("make an 8-bar bassline for one of your loops", 15, .home, .any),
            ("record 5 sounds around your house for your next beat", 15, .home, .day),
            ("finger drum 2 patterns on a table for 5 min", 5, .home, .day),
            ("beatbox one pattern for 5 min until it's clean", 5, .home, .day),
            ("make one slow beat with headphones on, 15 min", 15, .home, .night),
        ]),
        // MARK: art (no kind known)
        t("art", [
            ("fill one page with 10 quick sketches, 1 min each", 15, .home, .any),
            ("draw what's on your desk right now, 15 min", 15, .home, .any),
            ("copy one piece of art you like on paper", 30, .home, .any),
            ("go outside and draw one tree or house you see", 30, .out, .day),
            ("doodle with your other hand for 5 min", 5, .home, .any),
            ("draw the front of a card for a friend, 20 min", 30, .home, .any),
            ("draw 5 things from your kitchen, 3 min each", 15, .home, .day),
            ("draw your hand in 3 poses", 15, .home, .any),
            ("sketch your room from your bed, 15 min", 15, .home, .night),
            ("fill one page with patterns for 10 min", 15, .home, .night),
        ]),
        t("art", "drawing", [
            ("draw your hand in 3 different poses", 15, .home, .any),
            ("fill one page with 10 eyes, noses or mouths", 15, .home, .any),
            ("draw one character from your favorite book", 30, .home, .any),
            ("shade a sphere, a cube and a cone, 15 min", 15, .home, .any),
            ("draw your shoe as exactly as you can, 15 min", 15, .home, .any),
            ("draw a 4-panel comic", 30, .home, .any),
            ("draw one room in your house in 2-point perspective", 30, .home, .day),
            ("draw one face from 3 angles", 15, .home, .any),
            ("do 10 gesture sketches from memory, 1 min each", 15, .home, .night),
            ("draw the same cup 3 times: 5 min, 2 min, 30 sec", 15, .home, .night),
        ]),
        t("art", "painting", [
            ("paint one small flower using just 1 color", 15, .home, .day),
            ("mix 10 colors and make a swatch page", 15, .home, .any),
            ("paint the view out your window, 30 min", 30, .home, .day),
            ("finish the painting you started, 30 min", 30, .home, .day),
            ("paint a 10 min landscape from memory on a small card", 15, .home, .any),
            ("fill one sheet with 20 different brush strokes", 15, .home, .any),
            ("paint 3 tiny sunsets on one scrap of paper", 5, .home, .any),
            ("paint one piece of fruit from your kitchen", 30, .home, .day),
            ("sketch your next painting on paper, 10 min", 15, .home, .night),
            ("do 5 tiny value studies in grey, 2 min each", 15, .home, .night),
        ]),
        t("art", "photography", [
            ("take 20 photos of one object from different angles", 15, .either, .day),
            ("go outside and shoot 10 photos of shadows", 15, .out, .day),
            ("shoot a cup or a shoe like it's an ad, 10 shots", 15, .home, .day),
            ("take a 30 min golden-hour walk with your camera", 30, .out, .day),
            ("shoot 10 photos using only window light", 15, .home, .day),
            ("take a self portrait by the window, 10 tries", 15, .home, .day),
            ("find 5 reflections outside and shoot each one", 15, .out, .day),
            ("shoot 10 close-ups of textures around your house", 15, .home, .any),
            ("take 10 photos of the night sky from your window", 15, .home, .night),
            ("shoot 10 photos of one lamp-lit object in a dark room", 15, .home, .night),
        ]),
        // MARK: reading ({book} = the book they're on, by genre if Rilo knows it)
        t("reading", [
            ("read 10 pages of {book}", 15, .home, .any),
            ("read one chapter of {book}", 15, .home, .any),
            ("read 30 pages of {book}", 30, .home, .any),
            ("read {book} for 15 min without stopping", 15, .home, .any),
            ("read 5 pages of {book} out loud", 5, .home, .day),
            ("take {book} outside and read 20 pages", 30, .out, .day),
            ("go to the library and pick 2 books to try", 30, .out, .day),
            ("pick your next book off the shelf and read 5 pages", 5, .home, .any),
            ("read {book} in bed for 10 min", 15, .home, .night),
            ("write 3 lines about what just happened in {book}", 5, .home, .night),
        ]),
        // MARK: gaming (only off-screen: cards, board games, making games)
        t("gaming", [
            ("play uno or a card game with someone at home for 15 min", 15, .home, .any),
            ("sketch a map for a game you'd make, 10 min", 15, .home, .any),
            ("build a mini course out of lego or cardboard, 20 min", 30, .home, .day),
            ("play 3 games of chess or checkers with someone at home", 30, .home, .any),
            ("do one sudoku or crossword on paper", 15, .home, .any),
            ("write the rules for a board game you'd make, 10 min", 15, .home, .any),
            ("draw 5 characters for a game you'd make", 15, .home, .any),
            ("learn one card trick and do it 10 times", 15, .home, .any),
            ("make a 20-square board game on paper and play it once", 30, .home, .day),
            ("play cup toss or paper ball hoops to 21 with someone", 15, .home, .day),
            ("work on a rubik's cube for 10 min", 15, .home, .any),
            ("play 3 games of solitaire with real cards", 15, .home, .night),
        ]),
        // MARK: making videos
        t("videos", [
            ("write 3 ideas for your next video on paper", 5, .home, .any),
            ("film one 15-sec clip for your next video", 5, .either, .day),
            ("write 5 versions of the first line of your next video", 5, .home, .any),
            ("plan your next video shot by shot, 6 shots", 15, .home, .any),
            ("sketch 3 thumbnails for your next video on paper", 15, .home, .any),
            ("go outside and film 5 b-roll shots", 15, .out, .day),
            ("say your video intro out loud 5 times", 5, .home, .day),
            ("film 3 takes of your next video's hook", 15, .home, .day),
            ("write a script for a 30-sec video", 15, .home, .night),
            ("write 10 hook ideas for videos in a notebook", 15, .home, .night),
        ]),
        t("videos", "filming", [
            ("film 10 shots of one object from different angles", 15, .either, .day),
            ("practice 5 smooth walking shots outside", 15, .out, .day),
            ("film a 30-sec tour of your room", 15, .home, .day),
            ("try one new transition, 5 takes", 15, .either, .day),
            ("film water pouring in slow motion, 5 takes", 5, .either, .day),
            ("film 10 golden-hour b-roll shots", 30, .out, .day),
            ("talk to the camera for 1 min, 3 takes", 5, .home, .day),
            ("film 5 shots for your next video's intro", 15, .either, .day),
            ("light one shot with just a lamp, try 3 angles", 15, .home, .night),
            ("write a 6-shot list for your next video", 5, .home, .night),
        ]),
        t("videos", "editing", [
            ("cut one clip down to 15 sec", 15, .home, .any),
            ("sync one clip to a beat with 10 cuts", 15, .home, .any),
            ("color grade one shot 2 different ways", 15, .home, .any),
            ("finish the edit you left halfway, 30 min", 30, .home, .any),
            ("add captions to the first 30 sec of your last video", 15, .home, .any),
            ("make a 10-sec intro for your videos", 15, .home, .any),
            ("trim 10 sec of dead air from your last video", 15, .home, .any),
            ("edit one clip 3 ways: fast, slow and on the beat", 15, .home, .any),
            ("plan your next edit on paper: 8 cuts in order", 15, .home, .night),
            ("sketch 3 title designs for your next video on paper", 15, .home, .night),
        ]),
        // MARK: cooking
        t("cooking", [
            ("make a snack out of 3 things from the fridge", 15, .home, .any),
            ("make scrambled eggs 2 new ways", 15, .home, .day),
            ("make one sauce from scratch: salsa, pesto or dressing", 15, .home, .day),
            ("bake one batch of cookies or brownies", 30, .home, .day),
            ("make a smoothie with 3 fruits you've got", 5, .home, .day),
            ("make one dish of your favorite takeout at home", 30, .home, .day),
            ("make 10 pancakes from scratch for everyone at home", 30, .home, .day),
            ("make one grilled cheese and get it perfectly golden", 15, .home, .any),
            ("make tomorrow's breakfast tonight, 10 min", 15, .home, .night),
            ("make overnight oats for tomorrow, 5 min", 5, .home, .night),
            ("make a cup of tea and drink it slowly, 5 min", 5, .home, .night),
        ]),
        // MARK: outside
        t("outside", [
            ("walk for 15 min and leave your phone at home", 15, .out, .day),
            ("sit outside for 10 min with no headphones", 15, .out, .day),
            ("take a 20 min walk down a street you've never been on", 30, .out, .day),
            ("find 3 birds or bugs you can name, 15 min", 15, .out, .day),
            ("ride your bike around the block 3 times", 15, .out, .day),
            ("watch the sunset outside, all 15 min of it", 15, .out, .day),
            ("step outside for 5 min of fresh air", 5, .out, .day),
            ("collect 5 different leaves and name the trees", 15, .out, .day),
            ("walk to the nearest park and back, 30 min", 30, .out, .day),
            ("open your window and find 3 stars", 5, .home, .night),
            ("stand by an open window for 5 min and name 5 sounds", 5, .home, .night),
        ]),
        // MARK: friends (in person, never a text or a call)
        t("friends", [
            ("knock on a friend's door and go for a 20 min walk", 30, .out, .day),
            ("go to a friend's house for 1 hour", 30, .out, .day),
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
            ("write the next 3 steps of your build on paper", 5, .home, .night),
            ("draw a blueprint for a treehouse, 15 min", 15, .home, .night),
        ]),
        /* {project} = what they said they're building, else "your app" */
        t("building", "coding", [
            ("code one small button for {project}", 15, .home, .any),
            ("fix one bug in {project}", 15, .home, .any),
            ("add one new screen to {project}", 30, .home, .any),
            ("write 5 tests for one function in {project}", 15, .home, .any),
            ("rename 5 confusing variables in {project}", 15, .home, .any),
            ("build one tiny web page from scratch in 30 min", 30, .home, .any),
            ("solve one coding challenge in under 20 min", 15, .home, .any),
            ("write a script that does one boring task for you", 30, .home, .any),
            ("write the next 3 features for {project} on paper", 5, .home, .night),
            ("sketch the next screen of {project} on paper, 10 min", 15, .home, .night),
        ]),
        t("building", "lego/models", [
            ("build with lego for 15 min, no instructions", 15, .home, .any),
            ("finish the set you started, 30 min", 30, .home, .any),
            ("build a lego house with 4 walls and a roof", 30, .home, .any),
            ("build a lego car and roll it 10 feet", 15, .home, .any),
            ("build a tiny version of your room in 30 min", 30, .home, .any),
            ("rebuild your last build a new way, 20 min", 30, .home, .any),
            ("build a lego animal in exactly 5 min", 5, .home, .any),
            ("build a lego tower 30 bricks tall that stands", 15, .home, .any),
            ("build a lego marble course with 3 turns", 30, .home, .day),
            ("sketch your next build on paper, 10 min", 15, .home, .night),
        ]),
        // MARK: their why
        why("better grades", [
            ("do 10 min of the homework due soonest", 15, .home, .any),
            ("review today's notes for 10 min", 15, .home, .any),
            ("make 10 flash cards for your next test", 15, .home, .any),
            ("start the assignment due soonest and do 25 min", 30, .home, .any),
            ("quiz yourself on tomorrow's topic, 10 questions", 15, .home, .any),
            ("explain today's lesson out loud in 2 min", 5, .home, .any),
            ("write every assignment due this week on one page", 5, .home, .any),
            ("do 5 practice problems from your hardest class", 15, .home, .any),
            ("read 5 pages of your textbook and write 3 notes", 15, .home, .any),
            ("go through your flash cards 2 times before bed", 5, .home, .night),
        ]),
        /* {thing} = their own thing (basketball, guitar…); no thing known →
           these never show */
        why("get better at my thing", [
            ("practice {thing} for 15 min", 15, .either, .day),
            ("do 20 min of {thing} with no breaks", 30, .either, .day),
            ("practice the part of {thing} you're worst at, 15 min", 15, .either, .day),
            ("do your hardest {thing} drill 10 times in a row", 15, .either, .any),
            ("do your {thing} warm-up slow and clean, 5 min", 5, .either, .any),
            ("practice {thing} for 10 min before dinner", 15, .either, .day),
            ("show someone at home your newest {thing} move, 3 times", 5, .home, .any),
            ("write down 3 {thing} goals for this month", 5, .home, .any),
            ("plan tomorrow's {thing} practice: 3 parts, 10 min each", 5, .home, .night),
            ("write one {thing} win from this week and 1 fix", 5, .home, .night),
        ]),
        why("sleep more", [
            ("phone across the room, lights off in 10 min", 5, .home, .night),
            ("read 10 pages of {book} in bed", 15, .home, .night),
            ("set 1 alarm for tomorrow, then plug in across the room", 5, .home, .night),
            ("do 5 min of slow breathing: 4 in, 6 out", 5, .home, .night),
            ("write 3 things on your mind on paper, then sleep", 5, .home, .night),
            ("take a 10 min warm shower and get into bed", 15, .home, .night),
            ("do 5 min of slow stretching in bed", 5, .home, .night),
            ("dim the lights and lie still for 10 min", 15, .home, .night),
            ("go outside for 15 min of daylight so tonight's easier", 15, .out, .day),
            ("pick a bedtime and be in bed 15 min before it", 5, .home, .any),
        ]),
        why("more time with people", [
            ("ask someone at home how their day was, 5 min", 5, .home, .any),
            ("play 3 rounds of cards with someone at home", 30, .home, .any),
            ("eat dinner with your family, no phones, 30 min", 30, .home, .day),
            ("teach someone at home one card trick", 15, .home, .any),
            ("go for a 15 min walk with someone at home", 15, .out, .day),
            ("cook one snack with someone at home", 15, .home, .any),
            ("knock on a friend's door and hang out for 30 min", 30, .out, .day),
            ("play one board game with your family", 30, .home, .any),
            ("help cook dinner at home for 20 min", 30, .home, .day),
            ("write a 5-line thank-you note to someone at home", 15, .home, .night),
        ]),
        why("build something", [
            ("build one small piece of {project} in 15 min", 15, .home, .any),
            ("write the next 3 steps for {project} on paper", 5, .home, .any),
            ("sketch the next part of {project}, 10 min", 15, .home, .any),
            ("finish one small piece of {project}, 30 min", 30, .home, .any),
            ("fix the one part of {project} that bugs you most", 15, .home, .any),
            ("spend 25 min on {project}, then write where you stopped", 30, .home, .any),
            ("draw {project} finished, on one page", 15, .home, .any),
            ("show {project} to one person at home", 5, .home, .day),
            ("write one page about who {project} is for", 15, .home, .night),
            ("plan tomorrow's step for {project}, 5 min", 5, .home, .night),
        ]),
        why("just feel better", [
            ("go for a 10 min walk outside", 15, .out, .day),
            ("sit outside in the sun for 10 min", 15, .out, .day),
            ("stretch slowly on the floor for 5 min", 5, .home, .any),
            ("open the window and take 10 slow breaths", 5, .home, .any),
            ("lie on the floor for 5 min and do nothing", 5, .home, .any),
            ("drink a full glass of water, then stretch for 5 min", 5, .home, .any),
            ("take a 10 min shower and change your clothes", 15, .home, .any),
            ("doodle on paper for 10 min, no goal", 15, .home, .any),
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
            guard let thing = AboutModel.hobbies(a).first(where: { !$0.contains(" ") || $0.count <= 14 }) else { return nil }
            t = t.replacingOccurrences(of: "{thing}", with: thing)
        }
        if t.contains("{project}") {
            guard let p = project(a) else { return nil }
            t = t.replacingOccurrences(of: "{project}", with: p)
        }
        if t.contains("{book}") { t = t.replacingOccurrences(of: "{book}", with: book(a)) }
        return t == i.text ? i : Idea(text: t, minutes: i.minutes, place: i.place, when: i.when, tile: i.tile, detail: i.detail, needsHome: i.needsHome)
    }

    /// what they're building, in their words ("your soccer app"): from the
    /// chat ("building …"), else coding → "your app", else nil
    static func project(_ a: About) -> String? {
        if let f = a.facts.first(where: { $0.hasPrefix("building ") }) {
            var p = String(f.dropFirst(9)).trimmingCharacters(in: .whitespaces)
            for art in ["a ", "an ", "my ", "the "] where p.hasPrefix(art) { p = String(p.dropFirst(art.count)) }
            return p.isEmpty ? nil : "your \(p)"
        }
        if AboutModel.hobbies(a).contains(where: { $0.contains("coding") || $0.contains("app") }) { return "your app" }
        return nil
    }

    /// the book they're on, by the kind they said they read ("reads fantasy")
    static func book(_ a: About) -> String {
        let kinds = ["fantasy": "the fantasy book you're on", "mystery": "the mystery you're on",
                     "true stories": "the true story you're on", "comics": "the comic you're on"]
        for f in a.facts where f.hasPrefix("reads ") {
            if let b = kinds[String(f.dropFirst(6))] { return b }
        }
        return "the book you're on"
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
                add(("practice \(what) for 15 min", 15, .either, .day), "sports", sport)
                add(("do 10 slow, perfect reps of \(what)", 5, .either, .any), "sports", sport)
            } else if let r = f.range(of: " position: ") {
                let sport = String(f[..<r.lowerBound]), pos = String(f[r.upperBound...])
                if sports.contains(sport), let row = POSITION["\(sport) \(pos)"] { add(row, "sports", sport) }
            } else if f.hasPrefix("codes in "), (a.details["building"] ?? []).contains("coding") {
                let lang = String(f.dropFirst(9))
                guard lang != "something else", lang.count <= 14, let p = project(a) else { continue }
                add(("code one small button for \(p) in \(lang)", 15, .home, .any), "building", "coding")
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
