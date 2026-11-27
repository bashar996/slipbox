// DOM translation layer: swaps English UI strings for Arabic in place and restores them on switch back.
(function () {
  if (window.SBI18N || window.__sbI18n) return;
  window.__sbI18n = true;
  const D = {
    'Slipbox': 'Slipbox', 'Library': 'المكتبة', 'Reading': 'القراءة', 'Finding': 'الوصول', 'Writing': 'الكتابة', 'Brief, in your words, with the page': 'موجزة، بكلماتك، مع رقم الصفحة', 'Books, papers and talks you cite': 'الكتب والأوراق والمحاضرات التي تستشهد بها', 'Entry points, not categories': 'نقاط دخول، لا تصنيفات', 'How the box hangs together': 'كيف يترابط الصندوق', 'Drafts assembled from notes': 'مسودات تُبنى من الملاحظات', 'What you read, how you find it, and what you write from it.': 'ما تقرؤه، وكيف تجده، وما تكتبه منه.', 'Connections': 'الروابط', 'Outline': 'المخطط', 'Export': 'تصدير', '‹ Library': '› المكتبة', '‹ Projects': '› المشاريع', 'Go read something. Capture is one tap away.': 'اذهب واقرأ شيئًا. الالتقاط على بُعد نقرة واحدة.', 'Anything that occurs to you. You\'ll process it later.': 'أي شيء يخطر لك. ستعالجه لاحقًا.', 'No explanation yet.': 'لا شرح بعد.', 'More actions': 'إجراءات أخرى', 'Previous slip': 'البطاقة السابقة', 'Next slip': 'البطاقة التالية', 'Show the sequence': 'عرض التسلسل', 'Back to the note': 'العودة إلى الملاحظة', 'Back to the inbox': 'العودة إلى الوارد', 'Back': 'رجوع', 'Back to the library': 'العودة إلى المكتبة', 'All projects': 'كل المشاريع', 'Export as Markdown': 'تصدير بصيغة Markdown', 'Center on a random note': 'التمركز على ملاحظة عشوائية', 'Controls': 'عناصر التحكم', 'Views': 'طرق العرض', 'This page shows': 'تعرض هذه الصفحة', 'Context': 'السياق', 'Depth': 'العمق', '1 step': 'خطوة واحدة', '2 steps': 'خطوتان', 'Dismiss': 'إغلاق', 'Kind': 'النوع', 'Source': 'المصدر', 'Explain it in your own words': 'اشرحها بكلماتك', 'Empty bridge': 'جسر فارغ', 'Write notes you can think with.': 'اكتب ملاحظات تفكّر بها.',
    "A slip-box built on Sönke Ahrens'": 'صندوق بطاقات مبني على كتاب زونكه أرنس', 'How to Take Smart Notes': 'كيف تدوّن ملاحظات ذكية',
    ': capture, elaborate, connect, then write from what you already have.': ': التقط، ثم توسّع، ثم اربط، ثم اكتب مما لديك بالفعل.',
    'Email': 'البريد الإلكتروني', 'Continue with email': 'المتابعة بالبريد الإلكتروني', 'or': 'أو', 'Continue with Google': 'المتابعة باستخدام Google',
    'Check your inbox': 'تحقّق من بريدك', 'We sent a sign-in link to': 'أرسلنا رابط تسجيل الدخول إلى', '. It works once and expires in 15 minutes.': '. يعمل مرة واحدة وتنتهي صلاحيته خلال ١٥ دقيقة.',
    'Open the link': 'افتح الرابط', '(prototype)': '(نموذج أولي)', 'Use a different email': 'استخدم بريدًا آخر', 'Just looking?': 'تتصفّح فقط؟',
    'Explore a sample slip-box →': 'استكشف صندوقًا تجريبيًا ←', 'Search or jump to ID': 'ابحث أو انتقل إلى رقم', '+ Fleeting note': '+ ملاحظة عابرة',
    'Sequence': 'التسلسل', 'Random ↻': 'عشوائي ↻', 'Your first permanent note will appear here as': 'ستظهر أول ملاحظة دائمة هنا برقم',
    'Settings & data': 'الإعدادات والبيانات', 'Download a backup': 'تنزيل نسخة احتياطية', 'Sign out': 'تسجيل الخروج',
    'Your slip-box is empty': 'صندوقك فارغ', 'Every slip-box starts with one note. The connections come later, on their own.': 'كل صندوق يبدأ بملاحظة واحدة. الروابط تأتي لاحقًا، من تلقاء نفسها.',
    'Catch a fleeting thought': 'التقط فكرة عابرة', "Anything that occurs to you. Press N anywhere. You'll process it later.": 'أي شيء يخطر لك. اضغط N في أي مكان. ستعالجه لاحقًا.',
    'Read with a pen in hand': 'اقرأ والقلم في يدك', 'Add a source, then keep brief literature notes in your own words, with the page.': 'أضف مصدرًا، ثم دوّن ملاحظات قراءة موجزة بكلماتك، مع رقم الصفحة.',
    'Write permanent note 1': 'اكتب الملاحظة الدائمة 1', "One idea, in full sentences, as if for someone who hasn't read what you read.": 'فكرة واحدة، بجمل كاملة، كأنك تكتب لمن لم يقرأ ما قرأت.',
    '— process them →': '— عالجها ←', 'Slip-box': 'الصندوق', 'Permanent': 'دائمة', 'Answering:': 'إجابة عن:', 'SRC': 'مصدر',
    'No source: my own thinking': 'بلا مصدر: تفكيري الخاص', 'No explanation yet. Click to write one.': 'لا شرح بعد. انقر لتكتبه.',
    'Another question': 'سؤال آخر', 'Answer as': 'أجب في', 'In the sequence': 'في التسلسل', 'See in graph': 'اعرض في الشبكة',
    '+ Continue the thought as': '+ تابع الفكرة في', 'Links out ·': 'روابط صادرة ·', 'The note this pointed to was deleted.': 'حُذفت الملاحظة التي كان يشير إليها.',
    '+ Link to another note…': '+ اربط بملاحظة أخرى…', 'Backlinks ·': 'روابط واردة ·', 'Nothing points here yet.': 'لا شيء يشير إلى هنا بعد.',
    'Index entries': 'مداخل الفهرس', 'Create your first index entry →': 'أنشئ أول مدخل في الفهرس ←', '+ Add': '+ إضافة', 'Used in': 'مستخدمة في',
    '+ Add to a project…': '+ أضف إلى مشروع…', 'Split note': 'قسّم الملاحظة', 'Delete': 'حذف', 'Inbox': 'الوارد',
    'Fleeting notes are reminders, not knowledge. Process each within a day or two, or let it go.': 'الملاحظات العابرة تذكيرات لا معرفة. عالج كلًّا منها خلال يوم أو يومين، أو دعها تذهب.',
    'Inbox zero.': 'الوارد فارغ.', 'Go read something. Press N when a thought arrives.': 'اذهب واقرأ شيئًا. اضغط N حين تخطر لك فكرة.',
    'Pick a slip to process it.': 'اختر بطاقة لمعالجتها.', '‹ Inbox': '› الوارد', 'Processing': 'معالجة', 'of': 'من', 'Discard: not useful': 'تجاهل: غير مفيدة',
    "What's the idea, in your own words?": 'ما الفكرة، بكلماتك أنت؟', "Write it for someone who hasn't read the source. One idea per note.": 'اكتبها لمن لم يقرأ المصدر. فكرة واحدة لكل ملاحظة.',
    "This repeats the slip word for word. Say it differently; that's where the understanding happens.": 'هذا يكرر البطاقة حرفيًا. قلها بطريقة أخرى؛ فهنا يحدث الفهم.',
    'Which note does this follow?': 'أيّ ملاحظة تليها هذه؟', 'File it behind the note it builds on. It takes the next ID in that sequence, permanently.': 'احفظها خلف الملاحظة التي تبني عليها. ستأخذ الرقم التالي في ذلك التسلسل، بشكل دائم.',
    'after': 'بعد', 'becomes': 'تصبح', 'What else does it connect to, and why?': 'بماذا ترتبط أيضًا، ولماذا؟',
    "At least one link. A sentence on why it's interesting turns a link into a thought.": 'رابط واحد على الأقل. جملة عن سبب أهميته تحوّل الرابط إلى فكرة.',
    '+ Link to a note…': '+ اربط بملاحظة…', "This will be your first permanent note, so there's nothing to link to yet. That's fine.": 'ستكون هذه أول ملاحظة دائمة لديك، فلا شيء تربطها به بعد. لا بأس.',
    'File as': 'احفظ برقم', 'What just occurred to you?': 'ما الذي خطر لك للتو؟', 'Save to inbox': 'احفظ في الوارد',
    "Voice capture isn't available in this browser.": 'الإملاء الصوتي غير متاح في هذا المتصفح.', 'Process ›': 'عالج ‹', 'Recent slips': 'بطاقات حديثة', 'Jump back in': 'تابع من حيث توقفت',
    'Review': 'المراجعة', "A note's value is in its connections. Tend the box a little each day: give links their reasons, connect islands, make sure everything can be found.": 'قيمة الملاحظة في روابطها. اعتنِ بالصندوق قليلًا كل يوم: أعطِ الروابط أسبابها، واربط الجزر، وتأكد أن كل شيء يمكن العثور عليه.',
    "Nothing to review until you've filed a few notes.": 'لا شيء للمراجعة حتى تحفظ بضع ملاحظات.', 'Process your inbox →': 'عالج الوارد ←',
    'The box is in good shape. Every link has a reason and every note can be found.': 'الصندوق في حال جيدة. لكل رابط سبب ويمكن العثور على كل ملاحظة.',
    'Links without a reason': 'روابط بلا سبب', 'Islands: no links in or out': 'جزر: بلا روابط واردة أو صادرة', '+ Link to…': '+ اربط بـ…',
    'Not reachable from the index': 'لا يمكن الوصول إليها من الفهرس', 'You have no index entries yet.': 'لا مداخل في فهرسك بعد.', 'Create one →': 'أنشئ واحدًا ←',
    '+ Add to entry…': '+ أضف إلى مدخل…', 'Not yet confirmed': 'لم تُؤكَّد بعد', "It's in my words": 'إنها بكلماتي', "It's one idea": 'إنها فكرة واحدة', 'Split it': 'قسّمها',
    "Haven't seen these in a while": 'لم ترها منذ مدة', 'Random note ↻': 'ملاحظة عشوائية ↻',
    'Re-reading old notes next to new ones is where surprise connections come from.': 'إعادة قراءة الملاحظات القديمة بجانب الجديدة هي مصدر الروابط المفاجئة.',
    'Nothing to map yet. The graph grows as you file and link notes.': 'لا شيء لرسمه بعد. تنمو الشبكة كلما حفظت الملاحظات وربطتها.',
    'No connections yet. Link it to something, or continue the thought.': 'لا روابط بعد. اربطها بشيء ما، أو تابع الفكرة.',
    'Selected': 'المحددة', 'Open note': 'افتح الملاحظة', 'Center here': 'توسيط هنا', 'Tip: double-click a node to open it.': 'تلميح: انقر نقرًا مزدوجًا على عقدة لفتحها.',
    'Legend': 'المفتاح', 'Sequence (Folgezettel)': 'تسلسل (Folgezettel)', 'Link with a reason': 'رابط بسبب', 'Link without a reason': 'رابط بلا سبب', 'Island': 'جزيرة', 'Islands ·': 'الجزر ·',
    'Literature notes': 'ملاحظات القراءة', 'Short, selective, in your own words, with the page. They stay with their source. The thinking happens when you develop them into permanent notes.': 'قصيرة وانتقائية وبكلماتك، مع رقم الصفحة. تبقى مع مصدرها. يحدث التفكير حين تطوّرها إلى ملاحظات دائمة.',
    'Literature notes belong to a source.': 'ملاحظات القراءة تنتمي إلى مصدر.', "Add what you're reading first →": 'أضف ما تقرأه أولًا ←', 'While reading': 'أثناء القراءة',
    'Choose a source…': 'اختر مصدرًا…', 'Save literature note': 'احفظ ملاحظة القراءة', '+ Note': '+ ملاحظة', 'Develop →': 'طوّرها ←', 'No literature notes yet.': 'لا ملاحظات قراءة بعد.',
    'Sources': 'المصادر', 'Your reference manager. Every literature note and permanent note can point back here.': 'مدير مراجعك. كل ملاحظة قراءة وملاحظة دائمة يمكن أن تشير إلى هنا.',
    'Title': 'العنوان', 'Author': 'المؤلف', 'Year': 'السنة', 'Lit.': 'قراءة', 'Cited': 'مُقتبَس', "No sources yet. Add the book or paper you're reading.": 'لا مصادر بعد. أضف الكتاب أو الورقة التي تقرؤها.',
    'Book': 'كتاب', 'Paper': 'ورقة بحثية', 'Article': 'مقالة', 'Report': 'تقرير', 'Talk': 'محاضرة', 'Podcast': 'بودكاست', 'Essay': 'مقال', 'Workshop': 'ورشة عمل', 'Thesis chapter': 'فصل أطروحة', 'Book chapter': 'فصل كتاب',
    'Add source': 'أضف المصدر', 'Index': 'الفهرس', 'Entry points, not categories. A keyword points to one or two notes; the links and sequences do the rest.': 'نقاط دخول لا تصنيفات. تشير الكلمة المفتاحية إلى ملاحظة أو اثنتين؛ والروابط والتسلسلات تتكفّل بالباقي.',
    "No notes yet. Add one from a note's side panel.": 'لا ملاحظات بعد. أضف واحدة من اللوحة الجانبية لأي ملاحظة.', 'More than four notes here. Point to one entry note and let it link the rest.': 'أكثر من أربع ملاحظات هنا. أشِر إلى ملاحظة مدخل واحدة ودعها تربط البقية.',
    "No entries yet. Add a keyword you'd think to look up.": 'لا مداخل بعد. أضف كلمة مفتاحية قد تبحث عنها.', 'Add entry': 'أضف مدخلًا',
    'Projects': 'المشاريع', 'Never start from a blank page. Pull notes in, put them in order, then bridge the gaps.': 'لا تبدأ أبدًا من صفحة فارغة. اجلب الملاحظات، ورتّبها، ثم اردم الفجوات.',
    'notes': 'ملاحظات', 'Add': 'إضافة', 'Start a project when a cluster of notes wants to become something.': 'ابدأ مشروعًا حين تريد مجموعة من الملاحظات أن تصير شيئًا.',
    'Copy Markdown': 'نسخ Markdown', 'Export .md': 'تصدير ‎.md', 'Bridge · draft text, not a note': 'جسر · نص مسودة، لا ملاحظة', 'Write a bridge': 'اكتب جسرًا',
    'was deleted from the slip-box.': 'حُذفت من الصندوق.', 'Remove': 'إزالة', "No notes yet. Pull some in below, or from any note's side panel.": 'لا ملاحظات بعد. اجلب بعضها من الأسفل، أو من اللوحة الجانبية لأي ملاحظة.',
    '+ Pull in a note…': '+ اجلب ملاحظة…', '+ Bridge': '+ جسر', 'Delete project': 'احذف المشروع', 'Fleeting note': 'ملاحظة عابرة',
    "Don't polish it. Just catch it.": 'لا تُنقّحها. التقطها فقط.', '⌘↵ save · esc close': '⌘↵ حفظ · esc إغلاق', '↑↓ move': '↑↓ تنقّل', '↵ open': '↵ فتح', 'N capture': 'N التقاط', 'F focus': 'F تركيز',
    'Split into two notes': 'قسّم إلى ملاحظتين', 'Keep one idea per note. The second becomes the next note in this sequence and links back.': 'فكرة واحدة لكل ملاحظة. تصبح الثانية الملاحظة التالية في هذا التسلسل وترتبط بالأولى.',
    'keeps': 'تحتفظ', 'new': 'جديدة', 'Cancel': 'إلغاء', 'Split': 'قسّم', 'Settings': 'الإعدادات', 'Account': 'الحساب', 'Name': 'الاسم', 'Appearance': 'المظهر', 'Language': 'اللغة',
    'Method coaching': 'إرشاد المنهج', 'Your data': 'بياناتك', 'Download backup (.json)': 'تنزيل نسخة احتياطية (‎.json)', 'Export as Markdown': 'تصدير بصيغة Markdown',
    'Import backup…': 'استيراد نسخة احتياطية…', 'Delete all notes': 'احذف كل الملاحظات', 'Delete account': 'احذف الحساب', 'Type': 'اكتب', 'to confirm': 'للتأكيد',
    'Close menu': 'أغلق القائمة', 'Collapse sidebar  [': 'طيّ الشريط الجانبي  [', 'Collapse sidebar': 'طيّ الشريط الجانبي', 'Open a random note': 'افتح ملاحظة عشوائية',
    'Expand sidebar  [': 'توسيع الشريط الجانبي  [', 'Expand sidebar': 'توسيع الشريط الجانبي', 'Search  ⌘K': 'بحث  ⌘K', 'Search': 'بحث', 'Fleeting note  N': 'ملاحظة عابرة  N',
    'New fleeting note': 'ملاحظة عابرة جديدة', 'Account and settings': 'الحساب والإعدادات', 'Open menu': 'افتح القائمة', 'Before-you-file checklist': 'قائمة ما قبل الحفظ', 'Focus mode (F)': 'وضع التركيز (F)',
    'State the idea as a claim': 'صُغ الفكرة كادّعاء', "Explain it in your own words, as if to someone who hasn't read the source. Type [[2a]] to link inline.": 'اشرحها بكلماتك، كأنك تخاطب من لم يقرأ المصدر. اكتب [[2a]] لإضافة رابط داخل النص.',
    'Remove link': 'أزل الرابط', 'Why is this link interesting?': 'لماذا هذا الرابط مثير للاهتمام؟', 'State it as a claim': 'صُغها كادّعاء',
    'Explain it. Why is it true? What does it change about what you already know?': 'اشرحها. لماذا هي صحيحة؟ وماذا تغيّر فيما تعرفه؟', 'Search by ID or words…': 'ابحث بالرقم أو الكلمات…',
    'Why is this connection interesting?': 'لماذا هذه الصلة مثيرة للاهتمام؟', 'What does the author say, in your words? Two or three sentences.': 'ماذا يقول المؤلف، بكلماتك؟ جملتان أو ثلاث.',
    'Page': 'الصفحة', 'Remove source': 'أزل المصدر', 'Remove from entry': 'أزل من المدخل', 'Remove entry': 'أزل المدخل', 'New keyword…': 'كلمة مفتاحية جديدة…', 'New project title…': 'عنوان مشروع جديد…',
    'Working title': 'عنوان مبدئي', 'Move up': 'انقل لأعلى', 'Move down': 'انقل لأسفل', 'Remove from draft': 'أزل من المسودة', 'Write the sentence that gets the reader from one note to the next.': 'اكتب الجملة التي تنقل القارئ من ملاحظة إلى التالية.',
    'Remove bridge': 'أزل الجسر', 'Dictate': 'إملاء', 'Search notes, sources, index… or type an ID like 2a1': 'ابحث في الملاحظات والمصادر والفهرس… أو اكتب رقمًا مثل 2a1',
    'State the second idea as a claim': 'صُغ الفكرة الثانية كادّعاء', 'Move the second idea here.': 'انقل الفكرة الثانية إلى هنا.', 'Close': 'إغلاق', 'Theme': 'السمة', 'Dismiss': 'تجاهل',
    'Saved to inbox. Process it within a day or two.': 'حُفظت في الوارد. عالجها خلال يوم أو يومين.', "Voice capture isn't supported in this browser. Type it instead.": 'الإملاء الصوتي غير مدعوم في هذا المتصفح. اكتبها بدلًا من ذلك.',
    'Microphone access was blocked. Allow it in your browser settings.': 'حُظر الوصول إلى الميكروفون. اسمح به من إعدادات المتصفح.', "Couldn't hear anything. Try again.": 'لم يُسمع شيء. حاول مرة أخرى.',
    'Microphone unavailable.': 'الميكروفون غير متاح.', 'You need a few more notes for that.': 'تحتاج إلى بضع ملاحظات أخرى لذلك.', 'Delete note': 'احذف الملاحظة', 'Sign out?': 'تسجيل الخروج؟',
    "Your last changes couldn't be saved. Download a backup first, or they may be lost.": 'تعذّر حفظ آخر تغييراتك. نزّل نسخة احتياطية أولًا، وإلا فقد تضيع.',
    "You're offline. Changes made since you lost connection haven't synced yet and may be lost.": 'أنت غير متصل. التغييرات منذ انقطاع الاتصال لم تُزامَن بعد وقد تضيع.',
    'Sign out anyway': 'سجّل الخروج على أي حال', 'Backup downloaded.': 'نُزّلت النسخة الاحتياطية.', 'Download blocked by the browser.': 'حظر المتصفح التنزيل.', 'Markdown downloaded.': 'نُزّل ملف Markdown.',
    'That file is over 10 MB. Is it the right one?': 'حجم الملف أكبر من 10 ميغابايت. هل هو الملف الصحيح؟', "That file isn't valid JSON.": 'هذا الملف ليس JSON صالحًا.', 'Replace your slip-box?': 'استبدال صندوقك؟',
    "Couldn't read that file.": 'تعذّرت قراءة الملف.', 'No note with this ID': 'لا ملاحظة بهذا الرقم', 'Written in your own words': 'مكتوبة بكلماتك', "Tick when it isn't a paraphrase of the source": 'ضع علامة حين لا تكون إعادة صياغة للمصدر',
    'One idea only': 'فكرة واحدة فقط', 'If you wrote "and also", split it': 'إن كتبت «وأيضًا»، فقسّمها', 'Linked to at least one note': 'مرتبطة بملاحظة واحدة على الأقل', 'Add a link in the side panel': 'أضف رابطًا من اللوحة الجانبية',
    'Every link says why': 'كل رابط يذكر السبب', 'Add a link first': 'أضف رابطًا أولًا', 'Reachable from the index': 'يمكن الوصول إليها من الفهرس', 'Add it, or a note above it, to an index entry': 'أضفها، أو ملاحظة فوقها، إلى مدخل في الفهرس',
    'Exit focus': 'إنهاء التركيز', 'Focus': 'تركيز', 'Edit': 'تحرير', 'Done': 'تم', 'Filed. This note can stand on its own.': 'حُفظت. هذه الملاحظة قائمة بذاتها.', 'Before you file it': 'قبل أن تحفظها',
    'Deleted note': 'ملاحظة محذوفة', 'Missing note': 'ملاحظة مفقودة', '· going stale': '· بدأت تتقادم', 'Start a new line of thought': 'ابدأ خطًّا جديدًا من التفكير', 'Your first note': 'ملاحظتك الأولى',
    'Rephrase before filing.': 'أعد الصياغة قبل الحفظ.', 'Start with a one-line claim.': 'ابدأ بادّعاء في سطر واحد.', 'Explain it in a few sentences.': 'اشرحها في بضع جمل.', 'Choose where it goes in the sequence.': 'اختر موضعها في التسلسل.',
    'Link it to at least one note.': 'اربطها بملاحظة واحدة على الأقل.', 'Ready, though a link without a reason is easy to forget.': 'جاهزة، لكن الرابط بلا سبب يسهل نسيانه.', 'Ready to file.': 'جاهزة للحفظ.', 'Slip discarded.': 'تم تجاهل البطاقة.',
    'Nothing to tend to': 'لا شيء يحتاج إلى عناية', 'Around this note': 'حول هذه الملاحظة', 'Whole box': 'الصندوق كله', "Too long for a literature note. Keep only what you'll need, in your words.": 'طويلة جدًا لملاحظة قراءة. احتفظ بما ستحتاجه فقط، بكلماتك.',
    'Looks like a quote. Rephrase it, or keep the quote short and note the page.': 'تبدو اقتباسًا. أعد صياغتها، أو اختصر الاقتباس وسجّل رقم الصفحة.', 'Add the page so you can find it again.': 'أضف رقم الصفحة لتجدها مجددًا.',
    'Literature note': 'ملاحظة قراءة', 'Literature note saved.': 'حُفظت ملاحظة القراءة.', 'Nothing references this source yet.': 'لا شيء يشير إلى هذا المصدر بعد.', 'A source needs a title.': 'يحتاج المصدر إلى عنوان.',
    'Year should be a number, like 2017.': 'يجب أن تكون السنة رقمًا، مثل 2017.', 'That source is already in your list.': 'هذا المصدر موجود في قائمتك.', 'Source added. Take literature notes as you read it.': 'أُضيف المصدر. دوّن ملاحظات القراءة أثناء قراءته.',
    'Untitled project': 'مشروع بلا عنوان', 'Untitled': 'بلا عنوان', 'Draft downloaded as Markdown.': 'نُزّلت المسودة بصيغة Markdown.', 'Draft copied as Markdown.': 'نُسخت المسودة بصيغة Markdown.',
    'Clipboard blocked. Use Download instead.': 'الحافظة محظورة. استخدم التنزيل بدلًا من ذلك.', 'Clipboard unavailable. Use Download instead.': 'الحافظة غير متاحة. استخدم التنزيل بدلًا من ذلك.',
    'The notes stay in your slip-box. Only this draft and its bridges are removed.': 'تبقى الملاحظات في صندوقك. تُزال هذه المسودة وجسورها فقط.', 'Listening… tap to stop': 'أستمع… انقر للإيقاف', 'Speak': 'تحدّث',
    'Inbox is clear': 'الوارد فارغ', 'Toggle focus mode': 'تبديل وضع التركيز', 'Random note': 'ملاحظة عشوائية', 'Process inbox': 'عالج الوارد', 'Review the box': 'راجع الصندوق', 'Open graph': 'افتح الشبكة',
    'Switch to light mode': 'التبديل إلى الوضع الفاتح', 'Switch to dark mode': 'التبديل إلى الوضع الداكن', 'Light mode': 'الوضع الفاتح', 'Dark mode': 'الوضع الداكن', 'System': 'النظام', 'Dark': 'داكن',
    'Strong': 'قوي', 'Light': 'خفيف', 'Off': 'إيقاف', 'Checklist and a question on every note': 'قائمة تحقق وسؤال على كل ملاحظة', 'Checklist only': 'قائمة التحقق فقط', 'Just the tools': 'الأدوات فقط',
    'Sample account. Changes stay in this browser.': 'حساب تجريبي. تبقى التغييرات في هذا المتصفح.', 'Signed in with Google': 'مسجّل الدخول عبر Google', 'Signed in with an email link': 'مسجّل الدخول عبر رابط بريد إلكتروني',
    'Delete every note?': 'حذف كل الملاحظات؟', "This clears notes, slips, sources, literature notes, index and projects for this account. It can't be undone. Download a backup first.": 'سيمحو هذا الملاحظات والبطاقات والمصادر وملاحظات القراءة والفهرس والمشاريع لهذا الحساب. لا يمكن التراجع. نزّل نسخة احتياطية أولًا.',
    'Delete everything': 'احذف كل شيء', 'Your slip-box is empty.': 'صندوقك فارغ.', 'Delete your account?': 'حذف حسابك؟', 'Enter your email to continue.': 'أدخل بريدك الإلكتروني للمتابعة.',
    "That doesn't look like an email address.": 'لا يبدو هذا عنوان بريد إلكتروني.', 'Sent again ✓': 'أُرسل مجددًا ✓', 'Resend link': 'أعد إرسال الرابط', "Couldn't save": 'تعذّر الحفظ',
    'Offline · on this device': 'غير متصل · على هذا الجهاز', 'Saving…': 'جارٍ الحفظ…', 'Synced': 'متزامن', "Couldn't save your last change on this device. Storage may be full.": 'تعذّر حفظ آخر تغيير على هذا الجهاز. قد تكون مساحة التخزين ممتلئة.',
    "You're offline. Changes are kept on this device and sync when you reconnect.": 'أنت غير متصل. تُحفظ التغييرات على هذا الجهاز وتُزامَن عند عودة الاتصال.',
    'Capture': 'التقاط', 'Graph': 'الشبكة', 'Box': 'الصندوق', 'More': 'المزيد', 'Commands': 'الأوامر', 'Notes': 'الملاحظات', 'Recent': 'الأخيرة', 'Literature': 'القراءة',
    'just now': 'الآن', 'today': 'اليوم', 'yesterday': 'أمس', "That file doesn't look like a Slipbox export: no notes found.": 'لا يبدو هذا الملف تصديرًا من Slipbox: لم يُعثر على ملاحظات.',
    'What would someone who disagrees with this say?': 'ماذا سيقول من يخالف هذا الرأي؟', "What does this explain that you couldn't explain before?": 'ماذا تفسّر هذه مما لم تكن تستطيع تفسيره من قبل؟',
    'Which note you already have does this contradict?': 'أيّ ملاحظة لديك تناقضها هذه؟', 'If this is true, what follows from it?': 'إن كان هذا صحيحًا، فما الذي يترتب عليه؟', 'Where else have you seen the same pattern?': 'أين رأيت النمط نفسه أيضًا؟',
    'Undo': 'تراجع', 'Open': 'افتح', 'Delete note?': 'حذف الملاحظة؟', 'Replace': 'استبدل', 'Unknown': 'غير معروف', 'Desktop': 'الحاسوب', 'Mobile': 'الهاتف',
    '→': '←', '«': '»', '›': '‹', '+ Continue': '+ تابع'
  };
  const PL = {
    note: ['ملاحظة واحدة', 'ملاحظتان', 'ملاحظات', 'ملاحظة'], slip: ['بطاقة واحدة', 'بطاقتان', 'بطاقات', 'بطاقة'], link: ['رابط واحد', 'رابطان', 'روابط', 'رابطًا'],
    thing: ['أمر واحد', 'أمران', 'أمور', 'أمرًا'], day: ['يوم واحد', 'يومان', 'أيام', 'يومًا'], gap: ['فجوة واحدة', 'فجوتان', 'فجوات', 'فجوة'],
    lit: ['ملاحظة قراءة واحدة', 'ملاحظتا قراءة', 'ملاحظات قراءة', 'ملاحظة قراءة'], perm: ['ملاحظة دائمة واحدة', 'ملاحظتان دائمتان', 'ملاحظات دائمة', 'ملاحظة دائمة'],
    word: ['كلمة واحدة', 'كلمتان', 'كلمات', 'كلمة'], more: ['واحدة أخرى', 'اثنتان أخريان', 'أخرى', 'أخرى']
  };
  const P = (n, k) => { n = +n; const f = PL[k]; return n === 1 ? f[0] : n === 2 ? f[1] : n >= 3 && n <= 10 ? `${n} ${f[2]}` : `${n} ${f[3]}`; };
  const AGOW = { min: ['دقيقة', 'دقيقتين', 'دقائق', 'دقيقة'], h: ['ساعة', 'ساعتين', 'ساعات', 'ساعة'], day: ['يوم', 'يومين', 'أيام', 'يومًا'], month: ['شهر', 'شهرين', 'أشهر', 'شهرًا'] };
  const agoW = (n, k) => { n = +n; const f = AGOW[k]; return 'منذ ' + (n === 1 ? f[0] : n === 2 ? f[1] : n <= 10 ? `${n} ${f[2]}` : `${n} ${f[3]}`); };
  const AGO = s => { let m; if (s === 'just now') return 'الآن'; if ((m = s.match(/^(\d+) min ago$/))) return agoW(m[1], 'min'); if ((m = s.match(/^(\d+) h ago$/))) return agoW(m[1], 'h'); if ((m = s.match(/^(\d+) days? ago$/))) return agoW(m[1], 'day'); if ((m = s.match(/^(\d+) months? ago$/))) return agoW(m[1], 'month'); return null; };
  const R = [
    [/^Edited (.+)$/, (_, a) => 'عُدّلت ' + (AGO(a) || a)], [/^Last opened (.+)$/, (_, a) => 'آخر فتح ' + (AGO(a) || a)],
    [/^(\d+) notes? follows? it in the sequence$/, (_, n) => `${P(n, 'note')} تليها في التسلسل`], [/^(\d+) notes? links? to it$/, (_, n) => `${P(n, 'note')} تشير إليها`],
    [/^Delete (\S+)\?$/, (_, a) => `حذف ${a}؟`], [/^Delete "(.+)"\?$/, (_, a) => `حذف «${a}»؟`], [/^Remove "(.+)"\?$/, (_, a) => `إزالة «${a}»؟`],
    [/^The ID (\S+) stays reserved so the sequence never shifts; links to it will show as deleted\.$/, (_, a) => `يبقى الرقم ${a} محجوزًا كي لا يتغير التسلسل أبدًا، وستظهر الروابط إليه كمحذوفة.`],
    [/^Deleted (\S+)\.$/, (_, a) => `حُذفت ${a}.`], [/^Split from (\S+)\.$/, (_, a) => `مقسومة من ${a}.`], [/^Split into (\S+) and (\S+)\.$/, (_, a, b) => `قُسمت إلى ${a} و ${b}.`],
    [/^Open (\S+)$/, (_, a) => `افتح ${a}`], [/^Filed as (\S+)\.$/, (_, a) => `حُفظت برقم ${a}.`], [/^Next slip \((\d+)\)$/, (_, n) => `البطاقة التالية (${n})`],
    [/^This replaces everything with (\d+) notes, (\d+) slips and (\d+) sources from (.+)\. Download a backup first if you're unsure\.$/, (_, a, b, c, f) => `سيستبدل هذا كل شيء بـ ${a} ملاحظة و${b} بطاقة و${c} مصدر من ${f}. نزّل نسخة احتياطية أولًا إن لم تكن متأكدًا.`],
    [/^(\d+) slips? waiting in your inbox$/, (_, n) => `${P(n, 'slip')} في انتظارك في الوارد`], [/^(\d+) slips? waiting$/, (_, n) => `${P(n, 'slip')} في الانتظار`],
    [/^(\d+) links? without a reason$/, (_, n) => `${P(n, 'link')} بلا سبب`], [/^(\d+) days$/, (_, n) => P(n, 'day')],
    [/^(today|yesterday|\d+ days) · going stale$/, (_, a) => (a === 'today' ? 'اليوم' : a === 'yesterday' ? 'أمس' : P(parseInt(a, 10), 'day')) + ' · بدأت تتقادم'],
    [/^Linked (\S+) → (\S+)\. Say why in the list above\.$/, (_, a, b) => `رُبطت ${a} ← ${b}. اذكر السبب في القائمة أعلاه.`], [/^\+ (\d+) more$/, (_, n) => `+ ${P(n, 'more')}`],
    [/^(\d+) things? to tend to$/, (_, n) => `${P(n, 'thing')} بحاجة إلى عناية`], [/^(\d+) links? out · (\d+) in$/, (_, a, b) => `صادرة ${a} · واردة ${b}`],
    [/^(\d+) literature notes? belongs? to a deleted source\.$/, (_, n) => `${P(n, 'lit')} تابعة لمصدر محذوف.`],
    [/^(.+) · (.+) · (\d+) lit · (\d+) cited$/, (_, a, y, l, c) => `${a} · ${y === 'n.d.' ? 'بلا تاريخ' : y} · ${l} قراءة · ${c} اقتباس`],
    [/^(\d+) literature notes? will be deleted with it\. (\d+) permanent notes? keeps? their text but lose the citation\.$/, (_, a, b) => `ستُحذف معه ${P(a, 'lit')}، وستحتفظ ${P(b, 'perm')} بنصها لكنها ستفقد الإحالة.`],
    [/^The notes stay; only this entry point goes\. (\d+) notes? may become unreachable from the index\.$/, (_, n) => `تبقى الملاحظات؛ يُزال مدخل الفهرس هذا فقط. قد يتعذّر الوصول إلى ${P(n, 'note')} من الفهرس.`],
    [/^"(.+)" is already an entry\.$/, (_, a) => `«${a}» مدخل موجود بالفعل.`], [/^Nothing connects (\S+) and (\S+) yet\.$/, (_, a, b) => `لا شيء يربط ${a} و ${b} بعد.`],
    [/^(\d+) notes · ~(\d+) words$/, (_, a, b) => `${P(a, 'note')} · ~${P(b, 'word')}`], [/^· (\d+) gaps? to bridge$/, (_, n) => `· ${P(n, 'gap')} بحاجة إلى جسر`],
    [/^Good (morning|afternoon|evening), ?(.*)$/, (_, p, n) => (p === 'morning' ? 'صباح الخير' : 'مساء الخير') + (n ? `، ${n}` : '')],
    [/^(\d+) notes$/, (_, n) => P(n, 'note')],
    [/^No note (\S+) yet\. IDs are given when you file a note behind its neighbour\.$/, (_, a) => `لا ملاحظة برقم ${a} بعد. تُمنح الأرقام عند حفظ ملاحظة خلف جارتها.`],
    [/^Nothing matches "(.*)"\.$/, (_, a) => `لا نتائج لـ «${a}».`],
    [/^(\d+) notes · (\d+) in inbox · (\d+) sources · (\d+) literature notes$/, (_, a, b, c, d) => `${a} ملاحظة · ${b} في الوارد · ${c} مصدر · ${d} ملاحظة قراءة`],
    [/^This removes (\S+) and all of its data from this device and our servers\. It can't be undone\.$/, (_, a) => `سيُزيل هذا ${a} وكل بياناته من هذا الجهاز ومن خوادمنا. لا يمكن التراجع.`],
    [/^, p\. (.+)$/, (_, a) => `، ص ${a}`], [/^p\. (.+)$/, (_, a) => `ص ${a}`]
  ];
  function tr(s) {
    const core = s.trim(); if (!core) return null;
    let out = Object.prototype.hasOwnProperty.call(D, core) ? D[core] : AGO(core);
    if (out == null) for (const [re, f] of R) { const m = core.match(re); if (m) { out = f(...m); break; } }
    if (out == null) return null;
    const i = s.indexOf(core); return s.slice(0, i) + out + s.slice(i + core.length);
  }
  let lang = 'en';
  const OUT = new Set(Object.values(D)), MAXR = 3; let COUNT = new WeakMap();
  const latin = s => /[A-Za-z→«›]/.test(s);
  const budget = n => { const k = (COUNT.get(n) || 0) + 1; COUNT.set(n, k); return k <= MAXR; };
  const ORIG = new WeakMap(), DONE = new WeakMap(), AT = new WeakMap(), ATTRS = ['placeholder', 'title', 'aria-label'];
  const skip = p => !p || /^(SCRIPT|STYLE|TEXTAREA|NOSCRIPT)$/.test(p.nodeName) || (p.closest && p.closest('[data-no-i18n]'));
  function text(n) {
    if (skip(n.parentNode)) return;
    const cur = n.nodeValue;
    if (DONE.has(n) && DONE.get(n) === cur) { if (lang === 'en') { DONE.delete(n); n.nodeValue = ORIG.get(n); } return; }
    DONE.delete(n); if (lang === 'en' || OUT.has(cur.trim()) || !latin(cur)) return;
    const t = tr(cur); if (t != null && t !== cur && budget(n)) { OUT.add(t.trim()); ORIG.set(n, cur); DONE.set(n, t); n.nodeValue = t; }
  }
  function attr(el, a) {
    if (!el.hasAttribute(a) || el.closest('[data-no-i18n]')) return;
    const m = AT.get(el) || {}; AT.set(el, m); const cur = el.getAttribute(a), rec = m[a];
    if (rec && rec.done === cur) { if (lang === 'en') { el.setAttribute(a, rec.orig); delete m[a]; } return; }
    delete m[a]; if (lang === 'en' || OUT.has(cur.trim()) || !latin(cur)) return;
    const t = tr(cur); if (t != null && t !== cur && budget(el)) { OUT.add(t.trim()); m[a] = { orig: cur, done: t }; el.setAttribute(a, t); }
  }
  function walk(root) {
    if (root.nodeType === 3) return text(root);
    if (root.nodeType !== 1) return;
    ATTRS.forEach(a => attr(root, a));
    root.querySelectorAll('[placeholder],[title],[aria-label]').forEach(el => ATTRS.forEach(a => attr(el, a)));
    const w = document.createTreeWalker(root, NodeFilter.SHOW_TEXT); let n; const list = []; while ((n = w.nextNode())) list.push(n); list.forEach(text);
  }
  const mo = new MutationObserver(ms => {
    if (lang === 'en') return;
    for (const m of ms) {
      if (m.type === 'characterData') text(m.target);
      else if (m.type === 'attributes') attr(m.target, m.attributeName);
      else m.addedNodes.forEach(walk);
    }
  });
  function apply(l) {
    const h = document.documentElement; h.lang = l === 'ar' ? 'ar' : 'en'; h.dir = l === 'ar' ? 'rtl' : 'ltr';
  }
  function setLang(l) { lang = l === 'ar' ? 'ar' : 'en'; COUNT = new WeakMap(); try { localStorage.setItem('slipbox.lang', lang); } catch (e) {} apply(lang); if (document.body) walk(document.body); }
  function start() { mo.observe(document.body, { subtree: true, childList: true, characterData: true, attributes: true, attributeFilter: ATTRS }); if (lang === 'ar') walk(document.body); }
  try { lang = localStorage.getItem('slipbox.lang') || ((navigator.language || '').toLowerCase().startsWith('ar') ? 'ar' : 'en'); } catch (e) {}
  apply(lang);
  if (document.body) start(); else document.addEventListener('DOMContentLoaded', start);
  window.SBI18N = { tr, setLang, get lang() { return lang; } };
})();
