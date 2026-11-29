import Foundation

/// Rilo's "do this instead" ideas. Real, specific, short, in Rilo's voice.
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

    static let ALL: [Idea] = Array([
        // MARK: sports (any sport)
        t("sports", [
            ("watch one highlight of your favorite player, then go copy the move?", 15, .either, .day),
            ("10 minutes of footwork drills in your room?", 15, .home, .day),
            ("jump rope or jumping jacks for 5 minutes?", 5, .either, .day),
            ("stretch your legs for 10 minutes so practice feels easier?", 15, .home, .any),
            ("try a trick shot and film it?", 15, .either, .day),
            ("plank for as long as you can, then try to beat it?", 5, .home, .any),
            ("text a teammate to go practice together?", 5, .either, .day),
            ("go for a 15 minute jog to build your wind?", 15, .out, .day),
        ]),
        t("sports", "basketball", [
            ("ball-handling drills in the garage for 10 min?", 15, .home, .day),
            ("100 form shots, one hand, close to the hoop?", 15, .either, .day),
            ("go shoot around at the park court?", 30, .out, .day),
            ("defensive slides, 5 sets across the room?", 5, .home, .day),
            ("watch 5 min of a pro's handles, then try one?", 15, .either, .day),
            ("work on your weak-hand layups for 15 min?", 15, .out, .day),
            ("visualize 20 perfect free throws before bed?", 5, .home, .night),
            ("stretch your hips and ankles, 10 min, quietly?", 15, .home, .night),
        ]),
        t("sports", "basketball", home: true, [
            ("20 free throws in the driveway?", 15, .home, .day),
            ("around the world on your hoop, can you get it in one go?", 15, .home, .day),
            ("play a game of horse against yourself?", 15, .home, .day),
        ]),
        t("sports", "soccer", [
            ("juggle the ball, try to beat your record?", 15, .either, .day),
            ("50 touches with your weak foot against a wall?", 15, .either, .day),
            ("go take shots at the park goal?", 30, .out, .day),
            ("cone dribbling drills with shoes as cones?", 15, .either, .day),
            ("sprint ladders: 10 short sprints with rest?", 15, .out, .day),
            ("watch how a pro moves off the ball for 5 min?", 5, .either, .any),
            ("toe taps on the ball, 3 rounds of 30 seconds?", 5, .home, .day),
            ("stretch your hamstrings and hips, 10 min, quietly?", 15, .home, .night),
        ]),
        t("sports", "football", [
            ("throw the ball against a wall and catch it 50 times?", 15, .either, .day),
            ("run your routes at the park for 20 min?", 30, .out, .day),
            ("footwork ladder drills, chalk or tape works?", 15, .either, .day),
            ("50 push-ups in sets, whatever it takes?", 15, .home, .day),
            ("practice your stance and first step, 20 reps?", 5, .either, .day),
            ("study one play from your playbook?", 15, .home, .any),
            ("catch drills with a friend for 15 min?", 15, .out, .day),
            ("core work on the floor, 10 quiet minutes?", 15, .home, .night),
        ]),
        t("sports", "golf", [
            ("putting practice into a cup on the carpet?", 15, .home, .any),
            ("chipping into a bucket in the yard?", 15, .home, .day),
            ("50 slow practice swings, focus on tempo?", 15, .either, .day),
            ("go hit at the park field with a few old balls?", 30, .out, .day),
            ("practice your golf grip during a tv show?", 5, .home, .any),
            ("watch one swing lesson and try one tip?", 15, .either, .day),
            ("balance drill: hold your finish for 10 seconds?", 5, .home, .any),
            ("stretch your shoulders and back, 10 min?", 15, .home, .night),
        ]),
        t("sports", "baseball", [
            ("100 dry swings, work on your load?", 15, .either, .day),
            ("throw against a wall and field the bounce?", 15, .either, .day),
            ("go hit or throw at the park with a friend?", 30, .out, .day),
            ("glove work: 50 grounders off a wall?", 15, .either, .day),
            ("pitching motion in slow motion, 20 reps?", 5, .either, .day),
            ("tee work in the yard for 15 min?", 15, .home, .day),
            ("arm care stretches, 10 quiet minutes?", 15, .home, .any),
            ("study how your favorite hitter loads, 5 min?", 5, .either, .any),
        ]),
        t("sports", "tennis", [
            ("hit against a wall for 15 min?", 15, .either, .day),
            ("shadow swings, 30 forehands and 30 backhands?", 15, .either, .day),
            ("go to the park courts and serve a bucket?", 30, .out, .day),
            ("split-step and side-shuffle drills, 5 min?", 5, .either, .day),
            ("bounce the ball on your racket 100 times?", 5, .home, .day),
            ("watch one point from a pro and copy their footwork?", 15, .either, .day),
            ("serve toss practice, 30 clean tosses?", 5, .either, .day),
            ("wrist and shoulder stretches, 10 min?", 15, .home, .night),
        ]),
        // MARK: workout
        t("workout", [
            ("20 push-ups, 20 squats, 20 sit-ups?", 15, .home, .day),
            ("go for a 15 minute walk, no phone?", 15, .out, .day),
            ("stretch for 10 minutes on the floor?", 15, .home, .any),
            ("wall sit for as long as you can?", 5, .home, .any),
            ("plank challenge: beat yesterday's time?", 5, .home, .any),
            ("put on 3 songs and move the whole time?", 15, .home, .day),
            ("stairs up and down 10 times?", 5, .home, .day),
            ("slow breathing and a stretch before bed?", 5, .home, .night),
        ]),
        t("workout", "gym", [
            ("go get a quick session in?", 30, .out, .day),
            ("try one exercise you've never done, 3 sets?", 15, .either, .day),
            ("bodyweight version of your leg day, at home?", 15, .home, .day),
            ("mobility work for your hips, 10 min?", 15, .home, .any),
            ("50 push-ups in as few sets as you can?", 15, .home, .day),
            ("foam roll or stretch the muscles you hit today?", 15, .home, .night),
            ("core circuit: 3 rounds, no rest between moves?", 15, .home, .day),
        ]),
        t("workout", "running", [
            ("go for an easy 15 minute run?", 15, .out, .day),
            ("strides: 6 short fast runs with walks between?", 15, .out, .day),
            ("run a route you've never done?", 30, .out, .day),
            ("calf raises, 3 sets of 20?", 5, .home, .any),
            ("time a 1 mile loop, then try to beat it next time?", 15, .out, .day),
            ("hip and hamstring stretches, 10 min?", 15, .home, .night),
            ("single-leg balance, 1 min each side?", 5, .home, .any),
        ]),
        t("workout", "home workouts", [
            ("a 10 minute bodyweight circuit in your room?", 15, .home, .day),
            ("100 squats, split up however you want?", 15, .home, .day),
            ("plank, side plank, plank: 30 seconds each?", 5, .home, .any),
            ("lunges across the room and back, 5 times?", 5, .home, .day),
            ("glute bridges, 3 sets of 15, quietly?", 5, .home, .night),
            ("a slow 10 minute stretch routine?", 15, .home, .night),
            ("make up your own 5-move workout and do it?", 15, .home, .day),
            ("push-up ladder: 1, 2, 3… as high as you can?", 15, .home, .day),
        ]),
        // MARK: music
        t("music", [
            ("learn the first part of a song you like?", 30, .home, .day),
            ("play or sing along to one full song?", 5, .home, .day),
            ("listen to a new album start to finish, phone down?", 30, .home, .any),
            ("practice the part you always mess up, 10 times slow?", 15, .home, .day),
            ("learn the intro to the song you've had on repeat?", 15, .home, .day),
            ("hum a melody and record it as a voice memo?", 5, .home, .any),
            ("practice for 15 min with a metronome?", 15, .home, .day),
            ("listen to one song and pick out every instrument?", 5, .home, .night),
        ]),
        t("music", "guitar", [
            ("run your scales, slow then fast?", 15, .home, .day),
            ("learn one new chord and use it in a song?", 15, .home, .day),
            ("practice chord changes for 10 min?", 15, .home, .day),
            ("learn the riff from a song you like?", 30, .home, .day),
            ("fingerpick a song you know, quietly?", 15, .home, .night),
            ("tune up and play your favorite song once?", 5, .home, .any),
            ("strumming patterns with a metronome?", 15, .home, .day),
            ("write a 4-chord progression of your own?", 15, .home, .any),
        ]),
        t("music", "piano", [
            ("run your scales, both hands?", 15, .home, .day),
            ("learn the right hand of a song you like?", 30, .home, .day),
            ("practice the hard 4 bars, slow, 10 times?", 15, .home, .day),
            ("play a slow song with headphones on?", 15, .home, .night),
            ("sight-read one short piece?", 15, .home, .day),
            ("practice your chord inversions?", 15, .home, .any),
            ("make up a little melody and play it 3 ways?", 15, .home, .any),
            ("play one song you already know, all the way through?", 5, .home, .day),
        ]),
        t("music", "singing", [
            ("warm up with scales for 5 min?", 5, .home, .day),
            ("learn the words to one song by heart?", 15, .home, .any),
            ("record yourself singing one song and listen back?", 15, .home, .day),
            ("practice breathing: long slow notes, 10 of them?", 5, .home, .day),
            ("sing along to a full album side?", 30, .home, .day),
            ("work on the high part you always skip?", 15, .home, .day),
            ("hum softly through a song you're learning?", 5, .home, .night),
            ("write one verse of your own?", 15, .home, .any),
        ]),
        t("music", "making beats", [
            ("make a 4-bar loop from scratch?", 15, .home, .any),
            ("remake a beat you like by ear?", 30, .home, .any),
            ("finish a beat you started before?", 30, .home, .any),
            ("make a drum pattern with only 3 sounds?", 15, .home, .any),
            ("record a sound around your house and turn it into a beat?", 15, .home, .day),
            ("practice finger drumming on a table for 5 min?", 5, .home, .day),
            ("flip a sample from an old song into a new beat?", 30, .home, .any),
            ("make a slow, quiet beat with headphones on?", 15, .home, .night),
        ]),
        // MARK: art
        t("art", [
            ("fill one page with anything?", 15, .home, .any),
            ("draw what's on your desk right now?", 15, .home, .any),
            ("10 quick sketches, 1 minute each?", 15, .home, .any),
            ("copy a piece of art you like?", 30, .home, .any),
            ("go outside and draw what you see?", 30, .out, .day),
            ("doodle with your other hand for 5 min?", 5, .home, .any),
            ("draw a card for a friend?", 30, .home, .any),
            ("sketch your room before bed?", 15, .home, .night),
        ]),
        t("art", "drawing", [
            ("draw your hand in 3 different poses?", 15, .home, .any),
            ("one page of eyes, noses or mouths?", 15, .home, .any),
            ("draw a character from a show you like?", 30, .home, .any),
            ("shade a sphere, cube and cone?", 15, .home, .any),
            ("draw your shoe, as accurate as you can?", 15, .home, .any),
            ("make a comic with 4 panels?", 30, .home, .any),
            ("draw a room in your house in perspective?", 30, .home, .day),
            ("gesture sketches from memory, 10 of them?", 15, .home, .night),
        ]),
        t("art", "painting", [
            ("paint a small flower using just one color?", 15, .home, .day),
            ("mix 10 colors and make a swatch page?", 15, .home, .any),
            ("paint the view out your window?", 30, .home, .day),
            ("finish a painting you started?", 30, .home, .day),
            ("paint a quick sunset from memory?", 15, .home, .any),
            ("practice brush strokes on one sheet?", 15, .home, .any),
            ("paint a tiny sunset on a scrap of paper?", 5, .home, .any),
            ("plan your next painting with a quick sketch?", 15, .home, .night),
        ]),
        t("art", "photography", [
            ("take 20 photos of one object, all different angles?", 15, .either, .day),
            ("go outside and shoot shadows?", 15, .out, .day),
            ("shoot a cup or a shoe like it's an ad?", 15, .home, .day),
            ("golden-hour walk with your camera?", 30, .out, .day),
            ("pick your 5 best photos this month?", 15, .home, .any),
            ("edit one photo until it feels right?", 15, .home, .any),
            ("shoot a self portrait with window light?", 15, .home, .day),
            ("take 10 photos of the night sky from your window?", 15, .home, .night),
        ]),
        // MARK: reading
        t("reading", [
            ("read 20 pages?", 30, .home, .any),
            ("read one chapter?", 15, .home, .any),
            ("read for 10 minutes before bed?", 15, .home, .night),
            ("go read outside for a bit?", 30, .out, .day),
            ("pick your next book and read the first page?", 5, .home, .any),
            ("read a chapter of a book a friend recommended?", 15, .home, .any),
            ("read the first chapter of a book you've never tried?", 15, .home, .any),
            ("reread your favorite chapter?", 15, .home, .night),
        ]),
        // MARK: gaming
        t("gaming", [
            ("play a game you actually picked, one round?", 30, .home, .day),
            ("beat the level you're stuck on in your game?", 30, .home, .day),
            ("play a board or card game with someone at home?", 30, .home, .any),
            ("try a speedrun of one level?", 15, .home, .day),
            ("play a co-op game with a friend?", 30, .home, .day),
            ("solve a puzzle or crossword?", 15, .home, .night),
            ("make a game idea in your notes: name, goal, rules?", 15, .home, .any),
            ("try to beat your best time on a level you love?", 15, .home, .day),
        ]),
        // MARK: making videos
        t("videos", [
            ("write 3 ideas for your next video?", 5, .home, .any),
            ("film one 15-second clip right now?", 5, .either, .day),
            ("watch your last video and write down one fix?", 5, .home, .any),
            ("plan your next video shot by shot?", 15, .home, .any),
            ("make a thumbnail for a video idea?", 15, .home, .any),
            ("study one creator's first 5 seconds, then try it?", 15, .home, .day),
            ("go outside and film b-roll?", 30, .out, .day),
            ("write a script for a 30-second video?", 15, .home, .night),
        ]),
        t("videos", "filming", [
            ("film 10 shots of one object, all different angles?", 15, .either, .day),
            ("practice a smooth walking shot?", 15, .out, .day),
            ("film a quick day-in-the-life of your room?", 15, .home, .day),
            ("try a new transition you've seen?", 15, .either, .day),
            ("film water pouring in slow motion?", 5, .either, .day),
            ("film golden-hour b-roll?", 30, .out, .day),
            ("practice talking to the camera for 1 minute?", 5, .home, .day),
            ("light a shot with just a lamp?", 15, .home, .night),
        ]),
        t("videos", "editing", [
            ("cut one clip down to 15 seconds?", 15, .home, .any),
            ("sync a clip to a beat?", 15, .home, .any),
            ("color grade one shot two different ways?", 15, .home, .any),
            ("learn one new edit trick and use it?", 30, .home, .any),
            ("finish the edit you left halfway?", 30, .home, .any),
            ("add captions to your last video?", 15, .home, .any),
            ("recut a movie trailer to your own music?", 30, .home, .any),
            ("make a 10-second intro?", 15, .home, .any),
        ]),
        // MARK: cooking
        t("cooking", [
            ("make yourself a real snack?", 15, .home, .any),
            ("cook a new snack with what's in the fridge?", 30, .home, .day),
            ("make breakfast for tomorrow tonight?", 15, .home, .night),
            ("learn to make one sauce?", 15, .home, .day),
            ("bake cookies or brownies?", 30, .home, .day),
            ("make a smoothie with whatever fruit you've got?", 5, .home, .day),
            ("make your favorite takeout at home?", 30, .home, .day),
            ("make a cup of tea and sit with it?", 5, .home, .night),
        ]),
        // MARK: outside
        t("outside", [
            ("go for a 15 minute walk, no phone?", 15, .out, .day),
            ("sit outside for 10 minutes?", 15, .out, .day),
            ("take a walk you've never taken?", 30, .out, .day),
            ("find 3 birds or bugs you can name?", 15, .out, .day),
            ("ride your bike around the block?", 15, .out, .day),
            ("watch the sunset?", 15, .out, .day),
            ("open your window and find 3 stars?", 5, .home, .night),
            ("step outside for 5 minutes of fresh air?", 5, .out, .day),
        ]),
        // MARK: friends
        t("friends", [
            ("text a friend to hang out?", 5, .either, .day),
            ("call someone instead of scrolling?", 15, .either, .any),
            ("go see a friend in person?", 30, .out, .day),
            ("text a friend to make plans for this weekend?", 5, .either, .any),
            ("play a game with someone at home?", 30, .home, .any),
            ("send someone a voice memo?", 5, .either, .any),
            ("ask someone at home about their day?", 5, .home, .any),
            ("write a note to someone you haven't talked to in a while?", 15, .home, .night),
        ]),
        // MARK: building stuff
        t("building", [
            ("sketch a machine you'd want to build?", 15, .home, .any),
            ("work on your project for 15 min?", 15, .home, .any),
            ("build a chain reaction out of stuff in your room?", 30, .home, .day),
            ("take an old pen or toy apart and see how it works?", 30, .home, .day),
            ("build a phone stand out of cardboard?", 30, .home, .day),
            ("look up how your headphones work?", 15, .home, .any),
            ("plan the next step of your project before bed?", 5, .home, .night),
        ]),
        t("building", "coding", [
            ("ship one small thing in your project?", 30, .home, .any),
            ("fix one bug?", 15, .home, .any),
            ("build a tiny app or page from scratch?", 30, .home, .any),
            ("do one coding challenge?", 15, .home, .any),
            ("automate one annoying thing with a script?", 30, .home, .any),
            ("make a tiny game someone can beat in 1 minute?", 30, .home, .any),
            ("write down the next feature you want?", 5, .home, .any),
        ]),
        t("building", "lego/models", [
            ("build for 15 minutes?", 15, .home, .any),
            ("finish a set you started?", 30, .home, .any),
            ("build a lego house with no instructions?", 30, .home, .any),
            ("build a car that actually rolls?", 15, .home, .any),
            ("build a tiny version of your room?", 30, .home, .any),
            ("rebuild your last lego build a new way?", 30, .home, .any),
            ("build a lego animal in exactly 5 minutes?", 5, .home, .any),
            ("plan your next build with a quick sketch?", 15, .home, .night),
        ]),
        // MARK: their why
        why("better grades", [
            ("knock out 15 min of homework?", 15, .home, .any),
            ("review today's notes for 10 min?", 15, .home, .any),
            ("make 10 flash cards for your next test?", 15, .home, .any),
            ("start the assignment that's due soonest?", 30, .home, .any),
            ("quiz yourself on tomorrow's topic, 10 questions?", 15, .home, .any),
            ("explain today's lesson out loud to yourself?", 5, .home, .any),
            ("write down everything that's due this week?", 5, .home, .any),
            ("do 5 practice problems?", 15, .home, .any),
        ]),
        /* {thing} = their own thing (basketball, guitar…), {project} = what
           they said they're building; no thing known → these never show */
        why("get better at my thing", [
            ("practice {thing} for 15 min?", 15, .either, .day),
            ("pick one {thing} skill and do it 10 times in a row?", 15, .either, .any),
            ("watch someone great at {thing} for 5 min, then copy one move?", 15, .either, .day),
            ("write down one {thing} skill you want to have in a month?", 5, .home, .any),
            ("practice the {thing} skill you're worst at?", 15, .either, .day),
            ("record yourself doing {thing} and find one fix?", 15, .either, .day),
            ("plan tomorrow's {thing} practice?", 5, .home, .night),
            ("do your {thing} warm-up slower and cleaner than usual?", 5, .either, .any),
        ]),
        why("sleep more", [
            ("phone across the room, lights down?", 5, .home, .night),
            ("read a few pages instead?", 15, .home, .night),
            ("set tomorrow's alarm and put the phone away?", 5, .home, .night),
            ("slow breathing for 5 minutes?", 5, .home, .night),
            ("write down what's on your mind, then sleep?", 5, .home, .night),
            ("take a warm shower and get to bed?", 15, .home, .night),
            ("go outside for some daylight now so tonight's easier?", 15, .out, .day),
            ("pick a bedtime for tonight and stick to it?", 5, .home, .any),
        ]),
        why("more time with people", [
            ("text a friend to hang out?", 5, .either, .day),
            ("ask someone at home how their day was?", 5, .home, .any),
            ("call a grandparent or cousin?", 15, .either, .any),
            ("eat dinner without your phone?", 30, .home, .day),
            ("play a game with someone at home?", 30, .home, .any),
            ("text a friend to make plans for this weekend?", 5, .either, .any),
            ("teach someone at home a game or a trick you know?", 15, .home, .any),
            ("write a thank-you note to someone at home?", 15, .home, .night),
        ]),
        why("build something", [
            ("work on {project} for 15 min?", 15, .home, .any),
            ("write down the very next step for {project}?", 5, .home, .any),
            ("sketch the next part of {project}?", 15, .home, .any),
            ("finish one small piece of {project}?", 30, .home, .any),
            ("make a rough first version of {project} today?", 30, .home, .any),
            ("show {project} to someone?", 5, .either, .day),
            ("plan the next step for {project} before bed?", 5, .home, .night),
        ]),
        why("just feel better", [
            ("go for a 10 minute walk?", 15, .out, .day),
            ("stretch slowly to a song you love?", 5, .home, .any),
            ("open the window for some fresh air?", 5, .home, .any),
            ("put on a song you love and do nothing else?", 5, .home, .any),
            ("dance to one song like nobody's watching?", 5, .home, .day),
            ("slow breathing for 5 minutes?", 5, .home, .night),
            ("write down 3 good things from today?", 5, .home, .night),
            ("go sit outside in the sun?", 15, .out, .day),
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
        var pool = ALL.filter { isTheirs($0, a) && fits($0, night: night) }.compactMap { filled($0, a) }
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

    /// a steady shuffle: same order within the hour
    private static func mix(_ s: String, _ seed: Int) -> UInt64 {
        var h: UInt64 = 1469598103934665603 &+ UInt64(bitPattern: Int64(seed))
        for b in s.utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
        return h
    }
}
