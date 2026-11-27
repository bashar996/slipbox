// The sample slip-box (SEED in logic/slipbox-core.js), generated from the reference so every
// string and time offset is identical. Times are offsets from `now`; inject a fixed clock in tests.
// Use it for previews, tests and a debug-only "Load sample box" action (handover section 10).

import Foundation

private func seedNote(_ id: String, _ title: String, _ body: String, source: String, page: String,
                      links: [(String, String)], ago: Millis, ownWords: Bool = true, oneIdea: Bool = true, now: Millis) -> Note {
    Note(id: id, title: title, body: body, source: source, page: page,
         links: links.map { Link(to: $0.0, reason: $0.1) }, ownWords: ownWords, oneIdea: oneIdea,
         created: now - ago, edited: now - ago, visited: now - ago)
}

extension Box {
    /// The sample box about cognitive diversity and design process, with times relative to `now`.
    public static func sample(now: Millis) -> Box {
        Box(
            notes: [
                seedNote("1", "Cognitive diversity is about how people think, not who they are",
                         "Cognitive diversity means differences in how people represent a problem and search for solutions: their perspectives and heuristics. It correlates with background, but it is not the same thing.\n\nTreating the two as interchangeable makes teams look diverse on paper while thinking alike in the room.",
                         source: "page2007", page: "7", links: [("1a1", "Separates the construct from its proxy.")], ago: 21 * dayMs, now: now),
                seedNote("1a", "Diverse problem-solvers can beat the best individual solvers on hard problems",
                         "A group of capable people who think differently can outperform a group of the individually best people, because the best tend to think alike and get stuck in the same places.\n\nThe condition matters: it holds when the problem is hard and everyone is competent.",
                         source: "page2007", page: "137", links: [("2a1", "Applies the bonus to a specific phase of design.")], ago: 8 * dayMs, now: now),
                seedNote("1a1", "Identity diversity is only a proxy for cognitive diversity",
                         "Hiring for different backgrounds raises the odds of different ways of thinking, but it doesn't guarantee them. A team can be varied in identity and uniform in training, tools and incentives.",
                         source: "reynolds2017", page: "", links: [], ago: 16 * dayMs, now: now),
                seedNote("1a2", "The diversity bonus needs a hard problem",
                         "On routine problems, one good approach is enough and extra perspectives add little. The bonus appears when no single framing gets you all the way. That's when getting stuck in different places pays off.",
                         source: "page2007", page: "162", links: [("2a1", "Hard problems are mostly in the divergent phase.")], ago: 5 * dayMs, now: now),
                seedNote("1b", "Diverse framings feel inefficient even when they help",
                         "Teams with more varied perspectives report less confidence and more friction, while performing better. The discomfort is the signal of extra processing, not of failure.",
                         source: "rock2016", page: "", links: [("3b", "Explains why loud framings get rewarded: they feel smoother.")], ago: 4 * dayMs, now: now),
                seedNote("2", "Design is a process of alternating search and decision",
                         "Most accounts of the design process, however they draw it, describe the same rhythm: open up the space of possibilities, then close it down to commit.",
                         source: "", page: "", links: [("2b", "A second account of how the search actually happens.")], ago: 30 * dayMs, now: now),
                seedNote("2a", "The Double Diamond alternates divergence and convergence",
                         "Discover and Define form the first diamond (the problem), Develop and Deliver the second (the solution). Each diamond widens, then narrows.\n\nOn paper it reads as linear; in practice teams loop back between diamonds.",
                         source: "dc2007", page: "", links: [("1a", "Where diversity theory meets process.")], ago: 11 * dayMs, now: now),
                seedNote("2a1", "Cognitive diversity pays off most in the divergent phases of design",
                         "When a team is generating options, different ways of framing a problem widen the search space; each person gets stuck in a different place. Once the team narrows down, the same differences turn into friction unless there's a shared frame to judge by.\n\nSo the payoff is uneven. It's highest at the start of each diamond and drops as decisions get made. This is why [[1a2]] matters: the bonus only shows up when the problem is hard enough to need many framings.",
                         source: "page2007", page: "162", links: [("1a2", ""), ("1b", "Explains why teams cut divergence short.")], ago: 4 * minuteMs, now: now),
                seedNote("2a2", "Convergence needs a shared frame to judge by",
                         "Narrowing down requires agreeing on what \"better\" means. Without explicit criteria, diverse teams argue past each other, each judging by their own frame.",
                         source: "", page: "", links: [("3b", "Without a shared frame, the loudest view becomes the frame.")], ago: 3 * dayMs, now: now),
                seedNote("2b", "Designers solve by proposing, not by analysing first",
                         "Designers tend to learn about a problem by putting forward a solution and seeing how it fails. The conjecture comes first; the analysis follows from it.",
                         source: "cross2006", page: "", links: [("2a", "Proposing is how divergence actually happens: through artefacts.")], ago: 26 * dayMs, now: now),
                seedNote("2b1", "Sketching is a conversation with the problem",
                         "A sketch \"talks back\": it shows consequences the designer didn't intend, which reframes the problem. The material is a participant in the thinking.",
                         source: "schon1983", page: "", links: [("3c", "")], ago: 7 * dayMs, now: now),
                seedNote("3", "Facilitation shapes whose thinking gets heard",
                         "The format of a session decides which perspectives enter the discussion. Diversity on the team does nothing if the format filters it out.",
                         source: "", page: "", links: [("1b", "Facilitation is how the discomfort gets managed instead of avoided.")], ago: 2 * dayMs, now: now),
                seedNote("3a", "Group brainstorming loses ideas to production blocking",
                         "In open brainstorming, people wait their turn and forget or drop ideas. The same people working alone first, then pooling, produce more and better ideas.",
                         source: "diehl1987", page: "", links: [("3c", "The experimental basis for silent ideation.")], ago: 2 * dayMs, now: now),
                seedNote("3b", "In open critique, the loudest framing wins",
                         "The first confident framing anchors the discussion. Others respond to it rather than offering their own, and the group converges before it has diverged.",
                         source: "", page: "", links: [("2a2", "A shared frame is the alternative to volume.")], ago: 1 * dayMs, ownWords: false, now: now),
                seedNote("3c", "Run silent ideation before group critique",
                         "Give everyone time to frame and sketch alone, then share. It protects divergent thinking from early convergence.",
                         source: "", page: "", links: [("2a1", "Protects divergence from early convergence.")], ago: 1 * dayMs, now: now),
                seedNote("4", "A slip-box is a conversation partner, not an archive",
                         "Notes earn their keep when they talk back: when a new idea lands next to an old one and changes it. Storage alone produces nothing.",
                         source: "ahrens2017", page: "", links: [], ago: 40 * dayMs, oneIdea: false, now: now)
            ],
            fleeting: [
                Fleeting(id: "f1", text: "diversity helps early but slows decisions later? check Page ch. 7", origin: "Mobile · voice", ts: now - 1 * dayMs),
                Fleeting(id: "f2", text: "Reynolds & Lewis: speed, not just quality, improves w/ cognitive diversity", origin: "Web clip", ts: now - 1 * dayMs),
                Fleeting(id: "f3", text: "crit sessions: loudest framing wins. silent sketching first?", origin: "Desktop", ts: now - 2 * dayMs),
                Fleeting(id: "f4", text: "constraints as the shared frame for convergence?", origin: "Mobile", ts: now - 2 * dayMs),
                Fleeting(id: "f5", text: "is \"culture fit\" hiring the opposite of cognitive diversity?", origin: "Mobile", ts: now - 3 * dayMs),
                Fleeting(id: "f6", text: "Double Diamond looks linear on paper but teams loop back constantly", origin: "Book margin", ts: now - 5 * dayMs),
                Fleeting(id: "f7", text: "what makes a problem \"hard\" enough for the diversity bonus?", origin: "Book margin", ts: now - 6 * dayMs)
            ],
            sources: [
                Source(id: "page2007", author: "Scott E. Page", year: "2007", title: "The Difference", kind: "Book"),
                Source(id: "reynolds2017", author: "Reynolds & Lewis", year: "2017", title: "Teams Solve Problems Faster When They're More Cognitively Diverse", kind: "Article"),
                Source(id: "rock2016", author: "Rock & Grant", year: "2016", title: "Why Diverse Teams Are Smarter", kind: "Article"),
                Source(id: "dc2007", author: "Design Council", year: "2007", title: "Eleven Lessons: Managing Design in Eleven Global Brands", kind: "Report"),
                Source(id: "cross2006", author: "Nigel Cross", year: "2006", title: "Designerly Ways of Knowing", kind: "Book"),
                Source(id: "schon1983", author: "Donald Schön", year: "1983", title: "The Reflective Practitioner", kind: "Book"),
                Source(id: "diehl1987", author: "Diehl & Stroebe", year: "1987", title: "Productivity Loss in Brainstorming Groups", kind: "Paper"),
                Source(id: "ahrens2017", author: "Sönke Ahrens", year: "2017", title: "How to Take Smart Notes", kind: "Book")
            ],
            lit: [
                LitNote(id: "L-12", src: "page2007", text: "Perspectives are ways of representing a problem; heuristics are ways of searching within one.", page: "7"),
                LitNote(id: "L-14", src: "page2007", text: "Diverse groups beat the best individuals only when the problem is hard and the solvers are capable.", page: "162"),
                LitNote(id: "L-21", src: "cross2006", text: "Designers learn what the problem is by trying out solutions, not by analysing first.", page: ""),
                LitNote(id: "L-22", src: "schon1983", text: "The situation talks back to the designer; the drawing answers.", page: ""),
                LitNote(id: "L-30", src: "diehl1987", text: "Waiting your turn blocks idea production; people working alone, then pooling, produce more.", page: ""),
                LitNote(id: "L-31", src: "reynolds2017", text: "Teams high in cognitive diversity finished a strategy exercise faster, not just better.", page: ""),
                LitNote(id: "L-40", src: "rock2016", text: "Diverse teams felt less confident in their answers while being more accurate.", page: ""),
                LitNote(id: "L-50", src: "ahrens2017", text: "Writing is not the outcome of thinking; it is the medium in which thinking happens.", page: "")
            ],
            index: [
                IndexEntry(term: "Cognitive diversity", ids: ["1","1a"]),
                IndexEntry(term: "Design process", ids: ["2"]),
                IndexEntry(term: "Double Diamond", ids: ["2a"]),
                IndexEntry(term: "Design reasoning", ids: ["2b"]),
                IndexEntry(term: "Facilitation", ids: ["3"])
            ],
            projects: [
                Project(id: "p1", kind: "Essay", title: "When to diversify a design team", items: [
                    .note(id: "1a"),
                    .note(id: "1a2"),
                    .bridge(text: "If the bonus depends on the problem being hard, the next question is when, inside a project, the problems are hardest."),
                    .note(id: "2a"),
                    .note(id: "2a1"),
                    .note(id: "2a2"),
                    .note(id: "3c")
                ]),
                Project(id: "p2", kind: "Workshop", title: "Running inclusive critiques", items: [
                    .note(id: "3"),
                    .note(id: "3b"),
                    .note(id: "3c"),
                    .note(id: "1b")
                ])
            ]
        )
    }
}
