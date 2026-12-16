import Foundation

/// Curated real-world speaking scenarios across 5 languages × 3 fluency tiers (45 prompts).
/// Deterministically selects one prompt per day so morning rituals feel fresh without repetition.
public enum PromptLibrary {
    public static func dailyPrompt(
        for language: TargetLanguage,
        tier: FluencyTier,
        date: Date = .now,
        offset: Int = 0
    ) -> SpeakingPrompt {
        let pool = prompts(for: language, tier: tier)
        guard !pool.isEmpty else {
            return fallbackPrompt(language: language, tier: tier)
        }
        let dayIndex = max(0, SayPassCalendar.dayOfYearIndex(for: date) - 1 + offset)
        return pool[dayIndex % pool.count]
    }

    public static func prompts(for language: TargetLanguage, tier: FluencyTier) -> [SpeakingPrompt] {
        allPrompts.filter { $0.language == language && $0.tier == tier }
    }

    public static let allPrompts: [SpeakingPrompt] =
        spanishPrompts + frenchPrompts + japanesePrompts + koreanPrompts + germanPrompts

    // MARK: - Spanish

    private static let spanishPrompts: [SpeakingPrompt] = [
        SpeakingPrompt(
            id: "es-beg-1",
            language: .spanish,
            tier: .beginner,
            title: "Morning Coffee Order",
            scenario: "Order an iced latte with oat milk at a neighborhood café and ask if they have a warm pastry to go.",
            settingTag: "Café",
            vocabularyHints: [
                PromptHint(phrase: "Quisiera un café con hielo", meaning: "I would like an iced coffee"),
                PromptHint(phrase: "con leche de avena", meaning: "with oat milk"),
                PromptHint(phrase: "para llevar", meaning: "to go")
            ],
            expectedKeywords: ["café", "leche", "avena", "hielo", "llevar", "por favor", "gracias", "hola", "buenos"],
            sampleResponse: "Hola, buenos días. Quisiera un café con leche de avena y hielo, por favor. ¿Tienen un croissant caliente para llevar? Muchas gracias."
        ),
        SpeakingPrompt(
            id: "es-beg-2",
            language: .spanish,
            tier: .beginner,
            title: "Running Ten Minutes Late",
            scenario: "Leave a quick voice message for a friend letting them know the train is delayed and you will arrive in ten minutes.",
            settingTag: "Transit",
            vocabularyHints: [
                PromptHint(phrase: "Llego diez minutos tarde", meaning: "I am arriving ten minutes late"),
                PromptHint(phrase: "El tren está retrasado", meaning: "The train is delayed"),
                PromptHint(phrase: "Nos vemos pronto", meaning: "See you soon")
            ],
            expectedKeywords: ["tarde", "minutos", "tren", "perdón", "llego", "pronto", "hola", "espera"],
            sampleResponse: "Hola, perdón por la demora. El tren está un poco retrasado y llego diez minutos tarde. Ya estoy en camino, nos vemos pronto."
        ),
        SpeakingPrompt(
            id: "es-beg-3",
            language: .spanish,
            tier: .beginner,
            title: "Today's Simple Plan",
            scenario: "Describe three things you plan to do today—work or class, a meal, and one thing to relax tonight.",
            settingTag: "Daily Life",
            vocabularyHints: [
                PromptHint(phrase: "Hoy voy a...", meaning: "Today I am going to..."),
                PromptHint(phrase: "Después de trabajar", meaning: "After working"),
                PromptHint(phrase: "Por la noche", meaning: "In the evening")
            ],
            expectedKeywords: ["hoy", "voy", "mañana", "tarde", "noche", "comer", "trabajar", "estudiar", "caminar"],
            sampleResponse: "Buenos días. Hoy voy a estudiar por la mañana y luego voy a comer con mi amigo. Por la noche quiero caminar un poco y leer un libro."
        ),
        SpeakingPrompt(
            id: "es-int-1",
            language: .spanish,
            tier: .intermediate,
            title: "Recommend a Local Spot",
            scenario: "A friend is visiting your city for the weekend. Recommend your favorite spot for dinner, explain why you like it, and suggest what to order.",
            settingTag: "City Guide",
            vocabularyHints: [
                PromptHint(phrase: "Te recomiendo ir a...", meaning: "I recommend going to..."),
                PromptHint(phrase: "El ambiente es tranquilo", meaning: "The atmosphere is calm"),
                PromptHint(phrase: "Tienes que probar...", meaning: "You have to try...")
            ],
            expectedKeywords: ["recomiendo", "restaurante", "comida", "ciudad", "probar", "favorito", "ambiente", "cenar", "fin de semana"],
            sampleResponse: "Si vienes este fin de semana, te recomiendo ir a mi restaurante favorito cerca del centro. El ambiente es muy tranquilo y la comida siempre está fresca. Tienes que probar los tacos de pescado y reservar una mesa antes de las ocho."
        ),
        SpeakingPrompt(
            id: "es-int-2",
            language: .spanish,
            tier: .intermediate,
            title: "Reschedule a Meeting",
            scenario: "Explain politely to a teammate that an unexpected conflict came up this afternoon and propose two alternative times tomorrow.",
            settingTag: "Work",
            vocabularyHints: [
                PromptHint(phrase: "Me surgió un imprevisto", meaning: "Something unexpected came up"),
                PromptHint(phrase: "¿Podríamos mover la reunión?", meaning: "Could we move the meeting?"),
                PromptHint(phrase: "Me viene bien a las...", meaning: "It works well for me at...")
            ],
            expectedKeywords: ["reunión", "mañana", "tarde", "horario", "cambiar", "mover", "disculpa", "podríamos", "tiempo"],
            sampleResponse: "Hola, disculpa el aviso tan tarde, pero me surgió un imprevisto esta tarde. ¿Podríamos mover nuestra reunión para mañana? A mí me viene bien a las diez de la mañana o después de las dos. Avísame qué horario prefieres."
        ),
        SpeakingPrompt(
            id: "es-int-3",
            language: .spanish,
            tier: .intermediate,
            title: "Habit Worth Keeping",
            scenario: "Talk about one morning or evening habit that noticeably improved your focus over the past few months.",
            settingTag: "Reflection",
            vocabularyHints: [
                PromptHint(phrase: "Desde que empecé a...", meaning: "Since I started to..."),
                PromptHint(phrase: "Me ayuda a concentrarme", meaning: "It helps me focus"),
                PromptHint(phrase: "Al principio costaba", meaning: "At first it was tough")
            ],
            expectedKeywords: ["hábito", "mañana", "concentrarme", "teléfono", "caminar", "mejor", "empecé", "días", "ayuda"],
            sampleResponse: "Desde que empecé a dejar el teléfono lejos de la cama, mis mañanas cambiaron por completo. Al principio costaba bastante no revisar las redes sociales, pero ahora camino veinte minutos y me ayuda muchísimo a concentrarme durante todo el día."
        ),
        SpeakingPrompt(
            id: "es-adv-1",
            language: .spanish,
            tier: .advanced,
            title: "Remote Work Trade-offs",
            scenario: "Weigh the real trade-offs between working remotely and being in an office for someone early in their career.",
            settingTag: "Debate",
            vocabularyHints: [
                PromptHint(phrase: "Por un lado... por otro...", meaning: "On one hand... on the other..."),
                PromptHint(phrase: "El aprendizaje informal", meaning: "Informal learning"),
                PromptHint(phrase: "Depende en gran medida de", meaning: "It largely depends on")
            ],
            expectedKeywords: ["remoto", "oficina", "carrera", "aprendizaje", "ventajas", "equilibrio", "equipo", "aunque", "embargo"],
            sampleResponse: "Por un lado, el trabajo remoto te da una autonomía enorme y te ahorra horas de desplazamiento cada semana. Sin embargo, al principio de tu carrera se pierde mucho del aprendizaje informal que ocurre simplemente escuchando a compañeros con más experiencia. En mi opinión, un modelo híbrido logra el mejor equilibrio."
        ),
        SpeakingPrompt(
            id: "es-adv-2",
            language: .spanish,
            tier: .advanced,
            title: "Pitch a Small Idea",
            scenario: "Explain a tool or habit you wish existed to solve an everyday annoyance, and describe who would use it first.",
            settingTag: "Ideas",
            vocabularyHints: [
                PromptHint(phrase: "Resolvería un problema cotidiano", meaning: "It would solve an everyday problem"),
                PromptHint(phrase: "Lo que lo diferencia es", meaning: "What sets it apart is"),
                PromptHint(phrase: "Los primeros en adoptarlo", meaning: "The early adopters")
            ],
            expectedKeywords: ["problema", "idea", "solución", "usuarios", "cotidiano", "simple", "aplicación", "creo", "diferencia"],
            sampleResponse: "Me encantaría que existiera una herramienta sencilla para coordinar horarios reales entre amigos sin intercambiar veinte mensajes. Resolvería un problema cotidiano muy común en la universidad y en el trabajo. Lo que la diferenciaría sería su simplicidad absoluta y el respeto por la privacidad."
        ),
        SpeakingPrompt(
            id: "es-adv-3",
            language: .spanish,
            tier: .advanced,
            title: "A Book or Film Worth Revisiting",
            scenario: "Describe a film, book, or album you appreciated differently the second time you experienced it, and explain what shifted.",
            settingTag: "Culture",
            vocabularyHints: [
                PromptHint(phrase: "La primera vez que lo vi", meaning: "The first time I saw it"),
                PromptHint(phrase: "Con el paso del tiempo", meaning: "With the passage of time"),
                PromptHint(phrase: "Me llamó la atención", meaning: "What stood out to me")
            ],
            expectedKeywords: ["libro", "película", "primera", "segunda", "tiempo", "historia", "perspectiva", "atención", "detalles"],
            sampleResponse: "La primera vez que leí ese libro en el instituto me pareció simplemente una historia de aventuras. Con el paso del tiempo, al releerlo años después, me llamó mucho más la atención la forma sutil en que trata la paciencia y las decisiones pequeñas que definen una vida."
        )
    ]

    // MARK: - French

    private static let frenchPrompts: [SpeakingPrompt] = [
        SpeakingPrompt(
            id: "fr-beg-1",
            language: .french,
            tier: .beginner,
            title: "At the Boulangerie",
            scenario: "Ask for a traditional baguette, two croissants, and confirm whether you can pay by card.",
            settingTag: "Boulangerie",
            vocabularyHints: [
                PromptHint(phrase: "Je voudrais une baguette tradition", meaning: "I would like a traditional baguette"),
                PromptHint(phrase: "et deux croissants", meaning: "and two croissants"),
                PromptHint(phrase: "Je peux payer par carte ?", meaning: "Can I pay by card?")
            ],
            expectedKeywords: ["bonjour", "baguette", "croissants", "voudrais", "carte", "payer", "merci", "s'il vous plaît"],
            sampleResponse: "Bonjour ! Je voudrais une baguette tradition et deux croissants, s'il vous plaît. Est-ce que je peux payer par carte ? Merci beaucoup, bonne journée."
        ),
        SpeakingPrompt(
            id: "fr-beg-2",
            language: .french,
            tier: .beginner,
            title: "Weekend Plans",
            scenario: "Tell a friend what you are doing this Saturday morning and invite them to grab coffee after.",
            settingTag: "Social",
            vocabularyHints: [
                PromptHint(phrase: "Ce samedi matin", meaning: "This Saturday morning"),
                PromptHint(phrase: "Tu veux prendre un café ?", meaning: "Do you want to grab a coffee?"),
                PromptHint(phrase: "Vers midi", meaning: "Around noon")
            ],
            expectedKeywords: ["samedi", "matin", "café", "veux", "ami", "midi", "salut", "faire", "aller"],
            sampleResponse: "Salut ! Ce samedi matin je vais courir au parc et faire quelques courses. Si tu es libre vers midi, tu veux prendre un café près de la gare ?"
        ),
        SpeakingPrompt(
            id: "fr-beg-3",
            language: .french,
            tier: .beginner,
            title: "Introduce Your Neighborhood",
            scenario: "Describe two things you like about where you live—a quiet street, a park, or a nearby shop.",
            settingTag: "Home",
            vocabularyHints: [
                PromptHint(phrase: "J'habite dans un quartier calme", meaning: "I live in a quiet neighborhood"),
                PromptHint(phrase: "Près de chez moi", meaning: "Near my place"),
                PromptHint(phrase: "J'aime beaucoup", meaning: "I really like")
            ],
            expectedKeywords: ["habite", "quartier", "calme", "parc", "près", "aime", "café", "rue", "chez"],
            sampleResponse: "J'habite dans un quartier assez calme. Près de chez moi il y a un petit parc et une librairie que j'aime beaucoup. Le matin c'est très agréable de marcher là-bas."
        ),
        SpeakingPrompt(
            id: "fr-int-1",
            language: .french,
            tier: .intermediate,
            title: "Explain a Delay Politely",
            scenario: "Call a restaurant to say your table of four is stuck in traffic and ask if they can hold your reservation for fifteen minutes.",
            settingTag: "Dining",
            vocabularyHints: [
                PromptHint(phrase: "Nous avons une réservation", meaning: "We have a reservation"),
                PromptHint(phrase: "Nous sommes coincés dans les bouchons", meaning: "We are stuck in traffic"),
                PromptHint(phrase: "Pouvez-vous garder la table ?", meaning: "Can you hold the table?")
            ],
            expectedKeywords: ["réservation", "table", "retard", "minutes", "quatre", "garder", "désolé", "arriver", "bonjour"],
            sampleResponse: "Bonjour, je vous appelle au sujet de notre réservation pour quatre personnes à vingt heures. Nous sommes un peu en retard à cause de la circulation. Pouvez-vous garder notre table quinze minutes ? Merci beaucoup."
        ),
        SpeakingPrompt(
            id: "fr-int-2",
            language: .french,
            tier: .intermediate,
            title: "Why You Learn French",
            scenario: "Someone asks why you decided to practice speaking French every morning. Share your real motivation and one challenge.",
            settingTag: "Conversation",
            vocabularyHints: [
                PromptHint(phrase: "J'ai envie de parler naturellement", meaning: "I want to speak naturally"),
                PromptHint(phrase: "Le plus difficile pour moi", meaning: "The hardest part for me"),
                PromptHint(phrase: "Chaque matin", meaning: "Every morning")
            ],
            expectedKeywords: ["français", "parler", "matin", "apprendre", "difficile", "voyager", "habitude", "comprendre", "prononciation"],
            sampleResponse: "J'apprends le français parce que j'ai envie de voyager et de tenir une vraie conversation sans hésiter. Le plus difficile pour moi reste la vitesse à laquelle les gens parlent, donc pratiquer chaque matin pendant trente secondes m'aide énormément."
        ),
        SpeakingPrompt(
            id: "fr-int-3",
            language: .french,
            tier: .intermediate,
            title: "Describe a Memorable Meal",
            scenario: "Recall a meal you shared with friends or family that stood out—where you were, what you ate, and why it stuck with you.",
            settingTag: "Memories",
            vocabularyHints: [
                PromptHint(phrase: "Je me souviens d'un dîner", meaning: "I remember a dinner"),
                PromptHint(phrase: "On a passé des heures", meaning: "We spent hours"),
                PromptHint(phrase: "C'était simple mais délicieux", meaning: "It was simple but delicious")
            ],
            expectedKeywords: ["repas", "dîner", "amis", "famille", "souviens", "mangé", "délicieux", "soirée", "ensemble"],
            sampleResponse: "Je me souviens d'un dîner d'été chez des amis après une longue randonnée. On avait préparé des pâtes simples avec des tomates fraîches et du fromage. On a passé des heures à parler sur la terrasse et c'était une soirée inoubliable."
        ),
        SpeakingPrompt(
            id: "fr-adv-1",
            language: .french,
            tier: .advanced,
            title: "Attention in the Age of Feeds",
            scenario: "Share your perspective on why short-form feeds make deep focus harder and what boundary actually works for you.",
            settingTag: "Culture",
            vocabularyHints: [
                PromptHint(phrase: "Cela fragmente notre attention", meaning: "It fragments our attention"),
                PromptHint(phrase: "Mettre une friction volontaire", meaning: "Add deliberate friction"),
                PromptHint(phrase: "À long terme", meaning: "In the long run")
            ],
            expectedKeywords: ["attention", "téléphone", "réseaux", "concentration", "habitude", "friction", "matin", "temps", "cependant"],
            sampleResponse: "Les flux de vidéos courtes fragmentent notre attention dès le réveil, avant même qu'on ait choisi nos priorités de la journée. La simple volonté suffit rarement ; ce qui fonctionne vraiment à long terme, c'est d'ajouter une friction concrète qui transforme ce réflexe en moment utile."
        ),
        SpeakingPrompt(
            id: "fr-adv-2",
            language: .french,
            tier: .advanced,
            title: "Design a Better City Street",
            scenario: "If you could redesign one street in your city with a modest budget, what would you change first and why?",
            settingTag: "Urbanism",
            vocabularyHints: [
                PromptHint(phrase: "Si je pouvais réaménager", meaning: "If I could redesign"),
                PromptHint(phrase: "Donner la priorité aux piétons", meaning: "Prioritize pedestrians"),
                PromptHint(phrase: "Un espace plus vivant", meaning: "A livelier space")
            ],
            expectedKeywords: ["rue", "ville", "piétons", "arbres", "espace", "voitures", "vélo", "changer", "quartier"],
            sampleResponse: "Si je pouvais réaménager la rue principale près de chez moi, je réduirais la place des voitures pour élargir les trottoirs et planter des arbres. En donnant la priorité aux piétons et aux vélos, les petits commerces deviendraient immédiatement plus vivants et agréables."
        ),
        SpeakingPrompt(
            id: "fr-adv-3",
            language: .french,
            tier: .advanced,
            title: "Learning by Teaching",
            scenario: "Explain why trying to teach a concept to someone else reveals gaps in your own understanding faster than rereading notes.",
            settingTag: "Learning",
            vocabularyHints: [
                PromptHint(phrase: "On se rend vite compte", meaning: "You quickly realize"),
                PromptHint(phrase: "Formuler avec ses propres mots", meaning: "Phrase in your own words"),
                PromptHint(phrase: "L'illusion de maîtrise", meaning: "The illusion of mastery")
            ],
            expectedKeywords: ["expliquer", "comprendre", "enseigner", "mots", "notes", "apprendre", "question", "maîtrise", "clair"],
            sampleResponse: "Relire ses notes crée souvent une illusion de maîtrise parce que les phrases semblent familières. Dès qu'on essaie d'expliquer une idée à voix haute avec ses propres mots, on se rend vite compte des zones floues et on mémorise beaucoup plus durablement."
        )
    ]

    // MARK: - Japanese

    private static let japanesePrompts: [SpeakingPrompt] = [
        SpeakingPrompt(
            id: "ja-beg-1",
            language: .japanese,
            tier: .beginner,
            title: "Convenience Store Checkout",
            scenario: "Ask the cashier to warm up your bento, say you don't need a plastic bag, and pay with Suica or card.",
            settingTag: "Konbini",
            vocabularyHints: [
                PromptHint(phrase: "温めてください", meaning: "Please warm it up", romanization: "Atatamete kudasai"),
                PromptHint(phrase: "袋はいりません", meaning: "I don't need a bag", romanization: "Fukuro wa irimasen"),
                PromptHint(phrase: "カードでお願いします", meaning: "By card please", romanization: "Kādo de onegaishimasu")
            ],
            expectedKeywords: ["お願い", "温め", "袋", "いりません", "カード", "ありがとう", "すみません"],
            sampleResponse: "すみません、このお弁当を温めてください。袋はいりません。支払いはカードでお願いします。ありがとうございます。"
        ),
        SpeakingPrompt(
            id: "ja-beg-2",
            language: .japanese,
            tier: .beginner,
            title: "Morning Self-Intro",
            scenario: "Greet someone politely, say your name, what you study or do, and one hobby you enjoy on weekends.",
            settingTag: "Introduction",
            vocabularyHints: [
                PromptHint(phrase: "はじめまして", meaning: "Nice to meet you", romanization: "Hajimemashite"),
                PromptHint(phrase: "趣味は〜です", meaning: "My hobby is...", romanization: "Shumi wa ... desu"),
                PromptHint(phrase: "よろしくお願いします", meaning: "Pleased to meet you", romanization: "Yoroshiku onegaishimasu")
            ],
            expectedKeywords: ["おはよう", "はじめまして", "趣味", "週末", "好き", "よろしく", "です"],
            sampleResponse: "おはようございます。はじめまして。大学で勉強しています。趣味は散歩とコーヒーを飲むことです。どうぞよろしくお願いします。"
        ),
        SpeakingPrompt(
            id: "ja-beg-3",
            language: .japanese,
            tier: .beginner,
            title: "Favorite Food",
            scenario: "Tell a friend what food you love eating when you are tired and where you usually get it.",
            settingTag: "Food",
            vocabularyHints: [
                PromptHint(phrase: "一番好きな食べ物は", meaning: "My favorite food is", romanization: "Ichiban suki na tabemono wa"),
                PromptHint(phrase: "疲れたときに", meaning: "When I am tired", romanization: "Tsukareta toki ni"),
                PromptHint(phrase: "とても美味しいです", meaning: "It is very delicious", romanization: "Totemo oishii desu")
            ],
            expectedKeywords: ["好き", "食べ物", "ラーメン", "美味しい", "疲れ", "よく", "食べます"],
            sampleResponse: "私が一番好きな食べ物はラーメンです。疲れたときに家の近くのお店でよく食べます。スープがとても美味しいです。"
        ),
        SpeakingPrompt(
            id: "ja-int-1",
            language: .japanese,
            tier: .intermediate,
            title: "Ask for Train Directions",
            scenario: "Ask a station attendant which platform goes to Shibuya, how long the ride takes, and whether you need to transfer.",
            settingTag: "Station",
            vocabularyHints: [
                PromptHint(phrase: "何番線ですか", meaning: "Which platform is it?", romanization: "Nanbansen desu ka"),
                PromptHint(phrase: "乗り換えは必要ですか", meaning: "Is a transfer required?", romanization: "Norikae wa hitsuyō desu ka"),
                PromptHint(phrase: "どのくらいかかりますか", meaning: "How long does it take?", romanization: "Dono kurai kakarimasu ka")
            ],
            expectedKeywords: ["すみません", "渋谷", "番線", "乗り換え", "時間", "かかり", "ありがとう"],
            sampleResponse: "すみません、渋谷まで行きたいのですが、何番線から乗ればいいですか。途中で乗り換えは必要ですか。だいたいどのくらい時間がかかりますか。ありがとうございます。"
        ),
        SpeakingPrompt(
            id: "ja-int-2",
            language: .japanese,
            tier: .intermediate,
            title: "Describe Your Morning Routine",
            scenario: "Explain what your ideal weekday morning looks like from waking up until starting work or classes.",
            settingTag: "Routine",
            vocabularyHints: [
                PromptHint(phrase: "起きてすぐに", meaning: "Right after waking up", romanization: "Okite sugu ni"),
                PromptHint(phrase: "スマホを見る前に", meaning: "Before looking at my phone", romanization: "Sumaho o miru mae ni"),
                PromptHint(phrase: "気分がすっきりします", meaning: "My mind feels refreshed", romanization: "Kibun ga sukkiri shimasu")
            ],
            expectedKeywords: ["朝", "起き", "コーヒー", "スマホ", "前", "勉強", "仕事", "散歩", "毎日"],
            sampleResponse: "理想の朝は七時に起きて、スマホを見る前にコップ一杯の水を飲みます。それから日本語を少し話して、コーヒーをいれてから勉強を始めると一日中気分がすっきりします。"
        ),
        SpeakingPrompt(
            id: "ja-int-3",
            language: .japanese,
            tier: .intermediate,
            title: "Recommend a Trip",
            scenario: "Recommend a city or season to visit, mentioning the weather, one local dish, and one quiet thing to see.",
            settingTag: "Travel",
            vocabularyHints: [
                PromptHint(phrase: "おすすめは秋です", meaning: "I recommend autumn", romanization: "Osusume wa aki desu"),
                PromptHint(phrase: "涼しくて歩きやすい", meaning: "Cool and easy to walk around", romanization: "Suzushikute arukiyasui"),
                PromptHint(phrase: "ぜひ行ってみてください", meaning: "Definitely try going", romanization: "Zehi itte mite kudasai")
            ],
            expectedKeywords: ["おすすめ", "旅行", "季節", "天気", "景色", "食べ", "静か", "行って"],
            sampleResponse: "私のおすすめは秋の京都です。天気が涼しくて歩きやすいですし、朝の早い時間は神社がとても静かです。美味しい抹茶のお菓子もあるので、ぜひ行ってみてください。"
        ),
        SpeakingPrompt(
            id: "ja-adv-1",
            language: .japanese,
            tier: .advanced,
            title: "Small Daily Habits vs. Big Goals",
            scenario: "Explain why small repeatable daily habits often beat dramatic bursts of motivation when learning a skill.",
            settingTag: "Reflection",
            vocabularyHints: [
                PromptHint(phrase: "継続することの大切さ", meaning: "Importance of consistency", romanization: "Keizoku suru koto no taisetsusa"),
                PromptHint(phrase: "ハードルを下げる", meaning: "Lower the barrier", romanization: "Hādoru o sageru"),
                PromptHint(phrase: "結果的に大きな差になる", meaning: "Makes a big difference in the end", romanization: "Kekkateki ni ōkina sa ni naru")
            ],
            expectedKeywords: ["習慣", "毎日", "継続", "目標", "大切", "少し", "続ける", "差", "最初"],
            sampleResponse: "新しいスキルを身につけるとき、最初はやる気に任せて長時間頑張りがちですが、すぐ疲れてしまいます。むしろ毎日一分でも続けられるようにハードルを下げることで、結果的に一年後には大きな差が生まれると思います。"
        ),
        SpeakingPrompt(
            id: "ja-adv-2",
            language: .japanese,
            tier: .advanced,
            title: "Technology That Calms vs. Distracts",
            scenario: "Contrast one app or tool that genuinely makes your day calmer with one that steals your attention.",
            settingTag: "Technology",
            vocabularyHints: [
                PromptHint(phrase: "一方で", meaning: "On the other hand", romanization: "Ippō de"),
                PromptHint(phrase: "気づいたら時間が過ぎている", meaning: "Time flies before you notice", romanization: "Kizuitara jikan ga sugite iru"),
                PromptHint(phrase: "道具として使いこなす", meaning: "Use it intentionally as a tool", romanization: "Dōgu to shite tsukaikonasu")
            ],
            expectedKeywords: ["アプリ", "時間", "集中", "一方", "便利", "気", "道具", "使う", "生活"],
            sampleResponse: "予定やメモを静かに整理してくれるツールは頭の中を軽くしてくれます。一方で、おすすめ動画が次々流れるアプリは気づいたら三十分も過ぎてしまうことがあります。だからこそ、自分が主導権を持って道具として使う工夫が必要です。"
        ),
        SpeakingPrompt(
            id: "ja-adv-3",
            language: .japanese,
            tier: .advanced,
            title: "What Makes a Great Teammate",
            scenario: "Describe two traits you value most in someone you collaborate with on a tough project.",
            settingTag: "Work",
            vocabularyHints: [
                PromptHint(phrase: "一番信頼できるのは", meaning: "What builds trust most is", romanization: "Ichiban shinrai dekiru no wa"),
                PromptHint(phrase: "早めに共有する", meaning: "Share early", romanization: "Hayame ni kyōyū suru"),
                PromptHint(phrase: "相手の立場に立つ", meaning: "Stand in the other's shoes", romanization: "Aite no tachiba ni tatsu")
            ],
            expectedKeywords: ["チーム", "信頼", "共有", "問題", "相手", "大切", "プロジェクト", "一緒", "進める"],
            sampleResponse: "難しいプロジェクトで一番信頼できるのは、問題が起きたときに隠さず早めに共有してくれる人です。もう一つは、自分の担当だけでなく全体の流れを見て相手の立場に立てることだと思います。そういう仲間となら安心して挑戦できます。"
        )
    ]

    // MARK: - Korean

    private static let koreanPrompts: [SpeakingPrompt] = [
        SpeakingPrompt(
            id: "ko-beg-1",
            language: .korean,
            tier: .beginner,
            title: "Ordering Iced Americano",
            scenario: "Order an iced Americano for takeout at a Seoul café and ask for less ice.",
            settingTag: "Café",
            vocabularyHints: [
                PromptHint(phrase: "아이스 아메리카노 한 잔 주세요", meaning: "One iced Americano please", romanization: "Aiseu amerikano han jan juseyo"),
                PromptHint(phrase: "얼음은 적게 넣어 주세요", meaning: "Less ice please", romanization: "Eoreumeun jeokge neoeo juseyo"),
                PromptHint(phrase: "포장할게요", meaning: "I'll take it to go", romanization: "Pojanghalgeyo")
            ],
            expectedKeywords: ["안녕", "아메리카노", "주세요", "얼음", "포장", "감사합니다", "커피"],
            sampleResponse: "안녕하세요. 아이스 아메리카노 한 잔 주세요. 얼음은 조금 적게 넣어 주세요. 여기서 안 마시고 포장할게요. 감사합니다."
        ),
        SpeakingPrompt(
            id: "ko-beg-2",
            language: .korean,
            tier: .beginner,
            title: "Checking In With a Friend",
            scenario: "Ask a friend if they ate lunch yet and suggest meeting at six after class or work.",
            settingTag: "Friends",
            vocabularyHints: [
                PromptHint(phrase: "점심 먹었어?", meaning: "Did you eat lunch?", romanization: "Jeomsim meogeosseo?"),
                PromptHint(phrase: "여섯 시에 만날래?", meaning: "Want to meet at six?", romanization: "Yeoseot sie mannallae?"),
                PromptHint(phrase: "이따가 연락해", meaning: "Text me later", romanization: "Ittaga yeollakhae")
            ],
            expectedKeywords: ["안녕", "점심", "먹었", "여섯", "만나", "저녁", "같이", "연락"],
            sampleResponse: "안녕, 오늘 점심은 먹었어? 나는 수업이 다섯 시에 끝나. 괜찮으면 여섯 시에 역 앞에서 만나서 같이 저녁 먹을래? 이따가 연락해."
        ),
        SpeakingPrompt(
            id: "ko-beg-3",
            language: .korean,
            tier: .beginner,
            title: "Weather & Outfit",
            scenario: "Describe today's weather outside your window and what you plan to wear.",
            settingTag: "Daily Life",
            vocabularyHints: [
                PromptHint(phrase: "오늘 날씨가 맑아요", meaning: "Today's weather is clear", romanization: "Oneul nalssiga malgayo"),
                PromptHint(phrase: "조금 쌀쌀해서", meaning: "Because it's a bit chilly", romanization: "Jogeum ssalssalhaeseo"),
                PromptHint(phrase: "가벼운 재킷을 입을 거예요", meaning: "I'll wear a light jacket", romanization: "Gabyeoun jaekiseul ibeul geoyeyo")
            ],
            expectedKeywords: ["오늘", "날씨", "바람", "춥", "맑", "입을", "재킷", "아침"],
            sampleResponse: "오늘 아침에는 날씨가 맑지만 바람이 조금 차가워요. 그래서 따뜻한 스웨터랑 가벼운 재킷을 입고 나갈 거예요."
        ),
        SpeakingPrompt(
            id: "ko-int-1",
            language: .korean,
            tier: .intermediate,
            title: "Ask for a Restaurant Recommendation",
            scenario: "Ask a local coworker for a quiet restaurant nearby that serves good soup or noodles and isn't too spicy.",
            settingTag: "Dining",
            vocabularyHints: [
                PromptHint(phrase: "근처에 괜찮은 식당 있나요?", meaning: "Any good restaurants nearby?", romanization: "Geuncheoe gwaenchaneun sikdang innayo?"),
                PromptHint(phrase: "너무 맵지 않은 음식", meaning: "Food that isn't too spicy", romanization: "Neomu maepji aneun eumsik"),
                PromptHint(phrase: "추천해 주실 수 있어요?", meaning: "Could you recommend one?", romanization: "Chucheonhae jusil su isseoyo?")
            ],
            expectedKeywords: ["근처", "식당", "추천", "맵지", "국물", "점심", "조용", "맛있"],
            sampleResponse: "혹시 이 근처에 점심 먹기 좋은 조용한 식당 추천해 주실 수 있어요? 오늘은 따뜻한 국물 요리가 먹고 싶은데, 너무 맵지 않은 곳이면 좋겠어요."
        ),
        SpeakingPrompt(
            id: "ko-int-2",
            language: .korean,
            tier: .intermediate,
            title: "A Skill You Are Practicing",
            scenario: "Talk about one skill you are deliberately building right now, how you practice it, and what feels rewarding.",
            settingTag: "Growth",
            vocabularyHints: [
                PromptHint(phrase: "요즘 꾸준히 연습하고 있어요", meaning: "I've been practicing steadily lately", romanization: "Yojeum kkujunhi yeonseupago isseoyo"),
                PromptHint(phrase: "처음에는 어색했지만", meaning: "At first it felt awkward, but", romanization: "Cheoeumeneun eosaekhaetjiman"),
                PromptHint(phrase: "점점 자신감이 생겨요", meaning: "I'm gradually gaining confidence", romanization: "Jeomjeom jasingami saenggyeoyo")
            ],
            expectedKeywords: ["요즘", "연습", "매일", "처음", "자신감", "한국어", "말하기", "꾸준히"],
            sampleResponse: "저는 요즘 매일 아침 한국어로 말하는 연습을 꾸준히 하고 있어요. 처음에는 혼자 소리 내어 말하는 게 조금 어색했지만, 일주일쯤 지나니까 점점 자신감이 생기고 문장이 자연스럽게 나와요."
        ),
        SpeakingPrompt(
            id: "ko-int-3",
            language: .korean,
            tier: .intermediate,
            title: "Unplugging on Sunday",
            scenario: "Describe how you like to recharge on a slow Sunday afternoon without staring at screens.",
            settingTag: "Weekend",
            vocabularyHints: [
                PromptHint(phrase: "일요일 오후에는", meaning: "On Sunday afternoons", romanization: "Iryoil ohueneun"),
                PromptHint(phrase: "휴대폰을 잠시 내려놓고", meaning: "Put my phone down for a bit", romanization: "Hyudaepon-eul jamsi naeryeonoko"),
                PromptHint(phrase: "마음이 편해져요", meaning: "My mind feels at ease", romanization: "Maeumi pyeonhaejyeoyo")
            ],
            expectedKeywords: ["일요일", "산책", "휴대폰", "음악", "카페", "책", "쉬", "편해"],
            sampleResponse: "일요일 오후에는 휴대폰을 잠시 내려놓고 동네 공원을 천천히 산책하는 걸 좋아해요. 좋아하는 음악을 듣거나 조용한 카페에서 책을 읽으면 다음 주를 준비할 에너지가 생겨요."
        ),
        SpeakingPrompt(
            id: "ko-adv-1",
            language: .korean,
            tier: .advanced,
            title: "Accountability With Friends",
            scenario: "Explain why pursuing a hard habit with three close friends works better than broadcasting goals to strangers online.",
            settingTag: "Psychology",
            vocabularyHints: [
                PromptHint(phrase: "작은 모임의 힘", meaning: "The power of a small circle", romanization: "Jageun moimui him"),
                PromptHint(phrase: "보여주기식 목표", meaning: "Performative goals", romanization: "Boyeojugisik mokpyo"),
                PromptHint(phrase: "서로에게 솔직한 자극", meaning: "Honest motivation for each other", romanization: "Seoroege soljikan jageuk")
            ],
            expectedKeywords: ["친구", "습관", "모임", "목표", "함께", "자극", "꾸준히", "책임감", "서로"],
            sampleResponse: "많은 사람에게 목표를 공개하면 잠깐 칭찬을 받는 것만으로 이미 해낸 것 같은 착각이 들기 쉽습니다. 반면 가까운 친구 서너 명과 조용히 기록을 공유하면 보여주기식이 아니라 서로에게 솔직한 책임감이 생겨 훨씬 오래 지속됩니다."
        ),
        SpeakingPrompt(
            id: "ko-adv-2",
            language: .korean,
            tier: .advanced,
            title: "Design Simplicity",
            scenario: "Discuss why the best everyday apps feel calm and restrained instead of packing every screen with badges and pop-ups.",
            settingTag: "Design",
            vocabularyHints: [
                PromptHint(phrase: "본질에 집중하다", meaning: "Focus on the essence", romanization: "Bonjire jipjunghada"),
                PromptHint(phrase: "불필요한 소음을 줄이다", meaning: "Reduce unnecessary noise", romanization: "Bulpiryohan soeumeul jurida"),
                PromptHint(phrase: "오래 쓰게 되는 이유", meaning: "Why people keep using it", romanization: "Orae sseuge doeneun iyu")
            ],
            expectedKeywords: ["디자인", "단순", "집중", "기능", "사용자", "불필요", "앱", "차분", "이유"],
            sampleResponse: "매일 열어보는 앱일수록 화려한 장식보다 본질에 집중한 단순함이 훨씬 중요합니다. 불필요한 알림과 시각적 소음을 줄여야 사용자가 피로하지 않고, 결국 오랜 시간 신뢰하며 쓰게 됩니다."
        ),
        SpeakingPrompt(
            id: "ko-adv-3",
            language: .korean,
            tier: .advanced,
            title: "Changing Your Mind",
            scenario: "Share an opinion or assumption you changed over the last year and what real experience convinced you.",
            settingTag: "Perspective",
            vocabularyHints: [
                PromptHint(phrase: "예전에는 ~라고 생각했는데", meaning: "I used to think..., but", romanization: "Yejeoneneun ...rago saenggakaenneunde"),
                PromptHint(phrase: "직접 겪어 보니", meaning: "After experiencing it firsthand", romanization: "Jikjeop gyeokkeo boni"),
                PromptHint(phrase: "관점이 달라졌어요", meaning: "My perspective shifted", romanization: "Gwanjeomi dallajyeosseoyo")
            ],
            expectedKeywords: ["예전", "생각", "경험", "직접", "달라", "중요", "시간", "배웠", "관점"],
            sampleResponse: "예전에는 무조건 빠르게 많은 일을 끝내는 것이 가장 효율적이라고 생각했습니다. 그런데 직접 큰 프로젝트를 진행해 보니, 시작하기 전에 천천히 구조를 정리하는 삼십 분이 나중에 몇 시간의 시행착오를 줄여 준다는 걸 깨달았습니다."
        )
    ]

    // MARK: - German

    private static let germanPrompts: [SpeakingPrompt] = [
        SpeakingPrompt(
            id: "de-beg-1",
            language: .german,
            tier: .beginner,
            title: "Bakery Morning",
            scenario: "Order a pretzel, a black coffee to go, and thank the baker warmly.",
            settingTag: "Bäckerei",
            vocabularyHints: [
                PromptHint(phrase: "Ich hätte gern eine Brezel", meaning: "I would like a pretzel"),
                PromptHint(phrase: "einen schwarzen Kaffee zum Mitnehmen", meaning: "a black coffee to go"),
                PromptHint(phrase: "Vielen Dank, schönen Tag noch", meaning: "Thank you, have a nice day")
            ],
            expectedKeywords: ["guten", "morgen", "hätte", "brezel", "kaffee", "mitnehmen", "bitte", "danke"],
            sampleResponse: "Guten Morgen! Ich hätte gern eine Brezel und einen schwarzen Kaffee zum Mitnehmen, bitte. Kann ich mit Karte zahlen? Vielen Dank und einen schönen Tag noch."
        ),
        SpeakingPrompt(
            id: "de-beg-2",
            language: .german,
            tier: .beginner,
            title: "Meet After Work",
            scenario: "Tell a friend you finish at five today and ask if they want to take a walk or eat dinner together.",
            settingTag: "Friends",
            vocabularyHints: [
                PromptHint(phrase: "Ich bin um fünf fertig", meaning: "I finish at five"),
                PromptHint(phrase: "Hast du Lust auf...", meaning: "Do you feel like..."),
                PromptHint(phrase: "Schreib mir einfach", meaning: "Just text me")
            ],
            expectedKeywords: ["hallo", "heute", "fünf", "fertig", "lust", "essen", "spazieren", "zeit", "schreib"],
            sampleResponse: "Hallo! Ich bin heute um fünf Uhr mit der Arbeit fertig. Hast du Lust, danach zusammen spazieren zu gehen oder etwas zu essen? Schreib mir einfach kurz."
        ),
        SpeakingPrompt(
            id: "de-beg-3",
            language: .german,
            tier: .beginner,
            title: "Your Workspace",
            scenario: "Describe three things currently on your desk or table this morning.",
            settingTag: "Daily Life",
            vocabularyHints: [
                PromptHint(phrase: "Auf meinem Schreibtisch steht...", meaning: "On my desk there is..."),
                PromptHint(phrase: "Daneben liegt...", meaning: "Next to it lies..."),
                PromptHint(phrase: "Ich brauche das jeden Tag", meaning: "I need it every day")
            ],
            expectedKeywords: ["schreibtisch", "laptop", "wasser", "kaffee", "notizbuch", "liegt", "steht", "morgen"],
            sampleResponse: "Auf meinem Schreibtisch steht heute Morgen mein Laptop und ein großes Glas Wasser. Daneben liegt ein kleines Notizbuch mit meinen Aufgaben für heute."
        ),
        SpeakingPrompt(
            id: "de-int-1",
            language: .german,
            tier: .intermediate,
            title: "Missed Train Update",
            scenario: "Explain to a friend that you just missed your regional train, the next one leaves in twenty minutes, and suggest waiting inside the café.",
            settingTag: "Transit",
            vocabularyHints: [
                PromptHint(phrase: "Ich habe den Zug knapp verpasst", meaning: "I barely missed the train"),
                PromptHint(phrase: "Der nächste fährt in zwanzig Minuten", meaning: "The next leaves in twenty minutes"),
                PromptHint(phrase: "Warte am besten drinnen", meaning: "Best to wait inside")
            ],
            expectedKeywords: ["zug", "verpasst", "minuten", "nächste", "später", "café", "warte", "tut mir leid"],
            sampleResponse: "Hey, tut mir total leid, ich habe meinen Zug gerade um zwei Minuten verpasst. Der nächste fährt in zwanzig Minuten ab. Warte am besten schon drinnen im Café, ich bestelle dir dann einen Kaffee."
        ),
        SpeakingPrompt(
            id: "de-int-2",
            language: .german,
            tier: .intermediate,
            title: "A Walk Without Headphones",
            scenario: "Talk about how walking outside for fifteen minutes without podcasts or music changes your mood.",
            settingTag: "Focus",
            vocabularyHints: [
                PromptHint(phrase: "Ohne Kopfhörer spazieren", meaning: "Walk without headphones"),
                PromptHint(phrase: "Den Kopf frei bekommen", meaning: "Clear your head"),
                PromptHint(phrase: "Mir fallen bessere Ideen ein", meaning: "Better ideas come to mind")
            ],
            expectedKeywords: ["spazieren", "kopfhörer", "kopf", "ruhe", "ideen", "minuten", "draußen", "musik", "besser"],
            sampleResponse: "Wenn ich fünfzehn Minuten ohne Kopfhörer draußen spazieren gehe, bekomme ich sofort den Kopf frei. Normalerweise höre ich immer Podcasts, aber in der Ruhe fallen mir oft viel bessere Ideen für meine Arbeit ein."
        ),
        SpeakingPrompt(
            id: "de-int-3",
            language: .german,
            tier: .intermediate,
            title: "Weekend Cooking Plan",
            scenario: "Describe a simple meal you like cooking for friends and what ingredients you still need to pick up.",
            settingTag: "Cooking",
            vocabularyHints: [
                PromptHint(phrase: "Ich koche gern für Freunde", meaning: "I like cooking for friends"),
                PromptHint(phrase: "Ich muss noch einkaufen", meaning: "I still need to shop for"),
                PromptHint(phrase: "Es dauert nur dreißig Minuten", meaning: "It only takes thirty minutes")
            ],
            expectedKeywords: ["kochen", "freunde", "zutaten", "einkaufen", "gemüse", "einfach", "minuten", "lecker"],
            sampleResponse: "Am Wochenende koche ich gern Pasta mit geröstetem Gemüse für meine Freunde. Es dauert nur dreißig Minuten und schmeckt allen. Dafür muss ich heute Nachmittag noch frische Tomaten, Knoblauch und Basilikum einkaufen."
        ),
        SpeakingPrompt(
            id: "de-adv-1",
            language: .german,
            tier: .advanced,
            title: "Deep Work vs. Constant Availability",
            scenario: "Argue why teams produce noticeably better work when they protect two uninterrupted morning hours instead of answering messages instantly.",
            settingTag: "Work",
            vocabularyHints: [
                PromptHint(phrase: "Ungestörte Fokuszeit", meaning: "Uninterrupted focus time"),
                PromptHint(phrase: "Ständige Erreichbarkeit", meaning: "Constant availability"),
                PromptHint(phrase: "Unterm Strich", meaning: "At the end of the day")
            ],
            expectedKeywords: ["fokus", "nachrichten", "team", "arbeit", "stunden", "unterbrechung", "qualität", "morgen", "produktiv"],
            sampleResponse: "Ständige Erreichbarkeit fühlt sich zwar produktiv an, zerstört aber die eigentliche Tiefe unserer Arbeit. Wenn ein Team am Morgen zwei ungestörte Stunden für komplexe Aufgaben schützt, steigt die Qualität spürbar und unterm Strich werden Fragen sogar klarer beantwortet."
        ),
        SpeakingPrompt(
            id: "de-adv-2",
            language: .german,
            tier: .advanced,
            title: "Why Speaking Beats Passive Study",
            scenario: "Explain the difference between recognizing vocabulary on a screen and actively retrieving sentences out loud under gentle time pressure.",
            settingTag: "Language",
            vocabularyHints: [
                PromptHint(phrase: "Passives Wiedererkennen", meaning: "Passive recognition"),
                PromptHint(phrase: "Aktiv abrufen", meaning: "Actively retrieve"),
                PromptHint(phrase: "Der entscheidende Schritt", meaning: "The decisive step")
            ],
            expectedKeywords: ["sprechen", "vokabeln", "sprache", "aktiv", "passiv", "lernen", "laut", "gehirn", "übung"],
            sampleResponse: "Vokabeln auf einem Bildschirm wiederzuerkennen ist angenehm, aber es bereitet einen kaum auf ein echtes Gespräch vor. Erst wenn man Sätze laut formuliert und aktiv abruft, bildet das Gehirn die Verbindungen, die man im Alltag wirklich braucht."
        ),
        SpeakingPrompt(
            id: "de-adv-3",
            language: .german,
            tier: .advanced,
            title: "Craftsmanship in Software",
            scenario: "Describe a small detail in an app or physical object you use every day that shows someone genuinely cared about how it feels.",
            settingTag: "Craft",
            vocabularyHints: [
                PromptHint(phrase: "Liebe zum Detail", meaning: "Attention to detail"),
                PromptHint(phrase: "Es fühlt sich durchdacht an", meaning: "It feels thoughtfully made"),
                PromptHint(phrase: "Ohne aufdringlich zu wirken", meaning: "Without feeling intrusive")
            ],
            expectedKeywords: ["detail", "qualität", "durchdacht", "alltag", "einfach", "gefühl", "werkzeug", "ruhig", "nutzen"],
            sampleResponse: "Man merkt sofort, wenn ein Werkzeug mit echter Liebe zum Detail gestaltet wurde. Oft sind es unauffällige Dinge wie eine klare Typografie, schnelle Reaktionszeiten und das bewusste Weglassen unnötiger Knöpfe, sodass sich die Nutzung jeden Morgen ruhig und verlässlich anfühlt."
        )
    ]

    private static func fallbackPrompt(language: TargetLanguage, tier: FluencyTier) -> SpeakingPrompt {
        SpeakingPrompt(
            id: "fallback-\(language.rawValue)-\(tier.rawValue)",
            language: language,
            tier: tier,
            title: "Morning Check-In",
            scenario: "Describe your main plan for today in \(language.displayName).",
            settingTag: "Daily Life",
            vocabularyHints: [],
            expectedKeywords: [],
            sampleResponse: language.morningGreeting
        )
    }
}
