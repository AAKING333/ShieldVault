class HelpAnswer {
  const HelpAnswer(this.text, {this.followUps = const []});

  final String text;
  final List<String> followUps;
}

class _Intent {
  const _Intent(this.keywords, this.answer);

  final List<String> keywords;
  final HelpAnswer answer;
}

class HelpBot {
  static const greeting =
      'Assalam-o-Alaikum! Main ShieldVault ka offline guide hoon. '
      'Card add karna, fingerprint unlock, backup, renewal alerts, budget '
      'ya theme — jo bhi poochna ho, likhein ya neeche se topic choose karein. '
      'Main internet ke baghair jawab deta hoon.';

  static const quickQuestions = [
    'Card kaise add karun?',
    'Fingerprint kaam kyun nahi karta?',
    'Backup kaise banayein?',
    'PIN bhool gaya to?',
    'Light theme kaise lagayein?',
    'Kya mera data safe hai?',
  ];

  static const fallback = HelpAnswer(
    'Mujhe is sawal ka exact jawab nahi mila, lekin main in topics mein madad kar sakta hoon:\n\n'
    '• Card add karna aur number formats\n'
    '• Fingerprint / biometric unlock\n'
    '• Renewal alerts (CNIC, license, passport)\n'
    '• Subscriptions aur monthly budget\n'
    '• Document scan aur encrypted vault\n'
    '• Masked numbers aur clipboard\n'
    '• Backup aur restore\n'
    '• Screenshot lock aur security\n'
    '• Light / dark theme\n\n'
    'Bas topic ka naam likhein, jaise "backup" ya "fingerprint".',
    followUps: [
      'Card kaise add karun?',
      'Backup kaise banayein?',
      'Kya mera data safe hai?',
    ],
  );

  static final List<_Intent> _intents = [
    _Intent(
      const [
        'salam',
        'hello',
        ' hi ',
        ' hey ',
        'assalam',
        'kaise ho',
        'who are you',
        'tum kaun',
      ],
      const HelpAnswer(
        'Walaikum Assalam! Main ShieldVault ka help guide hoon. App ke baare mein kuch bhi poochein — '
        'cards, fingerprint, backup, alerts, budget ya security. Sab kuch offline chalta hai.',
        followUps: [
          'Card kaise add karun?',
          'Fingerprint kaam kyun nahi karta?',
        ],
      ),
    ),
    _Intent(
      const [
        'add card',
        'card add',
        'naya card',
        'card kaise',
        'new card',
        'card banana',
        'card dal',
        'add payment',
      ],
      const HelpAnswer(
        'Card add karna bohat aasan hai:\n\n'
        '1. Home screen par "Add payment card" dabayein (ya Vault → Payment → + Add card).\n'
        '2. Card ka naam likhein, jaise "HBL Visa".\n'
        '3. Number field mein card number ya Pakistani mobile number daalein.\n'
        '4. Expiry month/year select karein aur "Save to encrypted vault" dabayein.\n\n'
        'Number foran encrypt ho jata hai aur lists mein masked (•••• 1234) nazar aata hai.',
        followUps: [
          'Kaun se number formats accept hote hain?',
          'Masked number kaise dekhein?',
        ],
      ),
    ),
    _Intent(
      const [
        'format',
        'luhn',
        'number accept',
        'kaun se number',
        'mobile number',
        'phone number',
        '03',
        'jazz',
        'easypaisa',
        'valid number',
        'card number',
      ],
      const HelpAnswer(
        'Number field ye formats accept karta hai:\n\n'
        '• Bank card: 13–19 digits (Luhn check ke saath), jaise 4111 1111 1111 1111\n'
        '• Pakistani mobile: 03001234567 ya 0300 1234567\n'
        '• International: +923001234567 ya 00923001234567\n\n'
        'Spaces aur hyphens chalein ge. Adhoora number (jaise 0300123456) reject hoga. '
        'Field ke neeche bhi format guide likha hota hai. CVV kabhi store nahi hota.',
        followUps: ['Card kaise add karun?', 'Kya mera data safe hai?'],
      ),
    ),
    _Intent(
      const [
        'fingerprint',
        'biometric',
        'face unlock',
        'finger',
        'angutha',
        'biometrics',
        'face id',
      ],
      const HelpAnswer(
        'Fingerprint unlock aise kaam karta hai:\n\n'
        '1. Phone ki Settings mein fingerprint pehle se enrolled hona chahiye.\n'
        '2. Lock screen par "Use biometrics" dabayein aur sensor par ungli rakhein.\n'
        '3. Settings → "Test fingerprint unlock" se check kar sakte hain ke sab theek hai.\n\n'
        'Agar error aaye:\n'
        '• "No biometrics enrolled" → phone Settings mein fingerprint add karein.\n'
        '• "Temporarily locked" → 30 second wait karein ya master PIN use karein.\n'
        '• Face unlock sirf tab chalta hai jab phone ka face hardware strong biometric ho.\n\n'
        'Fingerprint fail ho to master PIN hamesha kaam karta hai.',
        followUps: ['PIN bhool gaya to?', 'PIN kaise change karun?'],
      ),
    ),
    _Intent(
      const [
        'pin bhool',
        'forgot',
        'bhool gaya',
        'bhool gayi',
        'password bhool',
        'recover pin',
        'pin recover',
        'yaad nahi',
      ],
      const HelpAnswer(
        'Agar master PIN/password bhool gaye hain:\n\n'
        '• App mein koi "reset PIN" option nahi hai — yeh security ke liye hai. '
        'Encryption key aapke credential se judi hoti hai.\n'
        '• Agar aapke paas encrypted backup (.svault) hai aur uska backup password yaad hai, '
        'to naya vault banakar backup restore kar sakte hain.\n'
        '• Backup bhi nahi hai to data recover nahi ho sakta — isi liye backup zaroor banayein.\n\n'
        '5 ghalat koshishon par 2 minute ka lock lagta hai; uske baad dobara koshish karein.',
        followUps: ['Backup kaise banayein?', 'Restore kaise karein?'],
      ),
    ),
    _Intent(
      const [
        'pin change',
        'change pin',
        'password change',
        'change password',
        'credential change',
        'pin badal',
        'naya pin',
      ],
      const HelpAnswer(
        'PIN ya password change karne ke liye:\n\n'
        '1. More → Security & settings kholein.\n'
        '2. "Change master PIN/password" par tap karein.\n'
        '3. Purana credential daalein, phir naya (PIN: 6–12 digits, password: kam az kam 10 characters).\n\n'
        'Aapka encrypted data wahi rehta hai — sirf unlock credential badalta hai.',
        followUps: ['PIN bhool gaya to?', 'Fingerprint kaam kyun nahi karta?'],
      ),
    ),
    _Intent(
      const [
        'backup',
        'export',
        'save file',
        'svault',
        'backup kaise',
        'back up',
      ],
      const HelpAnswer(
        'Encrypted backup banane ke liye:\n\n'
        '1. More → "Encrypted backup & restore" kholein.\n'
        '2. Export choose karein aur mazboot backup password dein (kam az kam 12 characters).\n'
        '3. .svault file phone mein save karein ya kisi aur device par bhej dein.\n\n'
        'File AES-256-GCM se encrypted hoti hai. Backup password yaad rakhein — '
        'uske baghair restore namumkin hai. Master PIN backup file mein store nahi hota.',
        followUps: ['Restore kaise karein?', 'Kya mera data safe hai?'],
      ),
    ),
    _Intent(
      const [
        'restore',
        'import',
        'recover backup',
        'nayi device',
        'new phone',
        'transfer',
        'wapas',
      ],
      const HelpAnswer(
        'Backup restore karne ke liye:\n\n'
        '1. Nayi device par app kholein aur "Restore an encrypted backup" choose karein '
        '(ya More → Encrypted backup & restore → Import).\n'
        '2. .svault file select karein.\n'
        '3. Wahi backup password daalein jo export ke waqt banaya tha.\n\n'
        'Cards, subscriptions, documents aur settings sab wapas aa jate hain. '
        'Restore ke baad naya master PIN set karein.',
        followUps: ['Backup kaise banayein?', 'PIN bhool gaya to?'],
      ),
    ),
    _Intent(
      const [
        'renewal',
        'expiry',
        'expire',
        'alert',
        'reminder',
        'notification',
        'cnic',
        'passport',
        'license',
        'nadra',
        'official card',
        'tax card',
        'health card',
      ],
      const HelpAnswer(
        'Renewal alerts ka tareeqa:\n\n'
        '1. Vault → Official → + Add card se CNIC, license, passport waghera add karein.\n'
        '2. Expiry date set karein.\n'
        '3. More → Settings mein reminder stages choose karein (60, 30, 14, 7, 3 din ya 24 ghante pehle).\n\n'
        'App local notifications bhejta hai — internet ki zaroorat nahi. '
        'Har official card ke saath renewal checklist bhi milti hai. '
        'Android 13+ par notification permission allow karna zaroori hai.',
        followUps: ['Card kaise add karun?', 'Subscription kaise link karun?'],
      ),
    ),
    _Intent(
      const [
        'subscription',
        'netflix',
        'spotify',
        'youtube',
        'link',
        'plan link',
        'recurring',
        'deduction',
      ],
      const HelpAnswer(
        'Subscription ko card se link karne ke liye:\n\n'
        '1. Card kholein → "Add" (Linked plans section) ya Home → "Link subscription".\n'
        '2. Service ka naam (Netflix, Spotify...), amount aur billing cycle set karein.\n'
        '3. Card select karein jis se charge hota hai.\n\n'
        'Agar card expire, block ya replace ho jaye to app us se jude sab plans ko '
        'foran flag kar deta hai taake aap payment update kar sakein.',
        followUps: ['Budget forecast kya hai?', 'Card kaise add karun?'],
      ),
    ),
    _Intent(
      const [
        'budget',
        'forecast',
        'monthly',
        'yearly',
        'spend',
        'kharcha',
        'plans screen',
        'total',
        'paisay',
      ],
      const HelpAnswer(
        'Plans screen aapka monthly budget dikhata hai:\n\n'
        '• Har active subscription ka monthly equivalent (weekly × 52/12, yearly / 12).\n'
        '• Card-wise aur category-wise breakdown.\n'
        '• Agle 30 din ke upcoming charges.\n'
        '• High-spend aur unused plans highlight hote hain.\n\n'
        'More → Settings mein monthly budget aur currency (PKR waghera) set karein '
        'to app budget limit ke qareeb hone par warn karta hai.',
        followUps: [
          'Subscription kaise link karun?',
          'Renewal alerts kaise kaam karte hain?',
        ],
      ),
    ),
    _Intent(
      const [
        'scan',
        'document',
        'camera',
        'photo',
        'id card scan',
        'upload',
        'tasveer',
        'scan kaise',
      ],
      const HelpAnswer(
        'Document scan karne ke liye:\n\n'
        '1. Home → "Scan document" ya Vault → Documents → Scan.\n'
        '2. Camera se document ki photo lein (5 pages tak). App crop/resize khud karta hai.\n'
        '3. Image encrypted database mein store hoti hai — gallery mein plain copy nahi banti.\n\n'
        'Dekhne ya share karne se pehle app dobara fingerprint/PIN maangta hai. '
        'Share ki gayi file sirf kuch seconds ke liye memory mein hoti hai.',
        followUps: ['Kya mera data safe hai?', 'Masked number kaise dekhein?'],
      ),
    ),
    _Intent(
      const [
        'mask',
        'masked',
        'reveal',
        'clipboard',
        'copy',
        'hold',
        'dabaye',
        'number dekh',
        'hidden',
        'chhupa',
      ],
      const HelpAnswer(
        'Sensitive numbers by default masked hote hain (•••• •••• •••• 1234):\n\n'
        '• Number par press-and-hold karein to poora number 10 second ke liye nazar aata hai.\n'
        '• Copy karne par clipboard 10 second baad khud clear ho jata hai.\n'
        '• Lists mein kabhi poora number nahi dikhta.\n\n'
        'Yeh public jagah par safe viewing ke liye hai.',
        followUps: ['Screenshot lock kya hai?', 'Card kaise add karun?'],
      ),
    ),
    _Intent(
      const [
        'screenshot',
        'screen shot',
        'screen record',
        'capture',
        'intrusion',
        '2 minute',
        'lockout',
        'screen capture',
      ],
      const HelpAnswer(
        'Screenshot protection do tarah se kaam karti hai:\n\n'
        '• Android 11–13: app screenshots aur screen recording BLOCK karta hai (FLAG_SECURE). '
        'Screen capture ki koshish par black/blank screen milti hai.\n'
        '• Android 14+: agar aap blocking off kar dein to app screenshot DETECT karta hai, '
        'vault foran lock karta hai aur 2 minute ka cooldown lagata hai.\n\n'
        'Settings mein "Block screenshots & screen recording" toggle hai. '
        'ADB ya kuch system-level captures detect nahi ho sakte — yeh Android ki limitation hai.',
        followUps: ['Kya mera data safe hai?', 'Auto-lock kya hai?'],
      ),
    ),
    _Intent(
      const [
        'theme',
        'light',
        'dark',
        'color',
        'rang',
        'roshni',
        'andhera',
        'appearance',
        'night mode',
        'day mode',
      ],
      const HelpAnswer(
        'Theme change karna bohat aasan hai:\n\n'
        '1. More → Security & settings → Appearance section.\n'
        '2. Light, Dark ya System (phone ke hisaab se) choose karein.\n\n'
        'Choice foran apply hoti hai aur save ho jati hai — lock screen par bhi lagti hai. '
        'Dono themes mein icons aur text high-contrast rakhe gaye hain.',
        followUps: [
          'Fingerprint kaam kyun nahi karta?',
          'Card kaise add karun?',
        ],
      ),
    ),
    _Intent(
      const [
        'safe',
        'security',
        'aes',
        'encrypt',
        'encryption',
        'hack',
        'privacy',
        'data safe',
        'mehfooz',
        'chori',
        'secure',
      ],
      const HelpAnswer(
        'Aapka data kai layers se mehfooz hai:\n\n'
        '• Database SQLCipher se encrypted hai (AES-256) — key random 256-bit hai.\n'
        '• Key Android Keystore-backed secure storage mein rakhi jati hai.\n'
        '• PIN/password Argon2id se hash hota hai — plain text kabhi store nahi hota.\n'
        '• Backups AES-256-GCM + Argon2id se encrypted hote hain.\n'
        '• App mein internet permission hi nahi hai — koi cloud, ads ya analytics nahi.\n'
        '• Screenshot blocking, auto-lock aur 5 ghalat koshishon par 2 minute cooldown.\n\n'
        'Sab kuch aapke phone par hi rehta hai.',
        followUps: ['Backup kaise banayein?', 'Screenshot lock kya hai?'],
      ),
    ),
    _Intent(
      const [
        'offline',
        'internet',
        'cloud',
        'server',
        'account',
        'login',
        'sign up',
        ' net ',
      ],
      const HelpAnswer(
        'ShieldVault 100% offline hai:\n\n'
        '• Release app mein INTERNET permission hi nahi hai.\n'
        '• Koi account, sign-up, cloud sync ya server nahi.\n'
        '• Notifications bhi local schedule hoti hain, push server se nahi aatin.\n\n'
        'Data sirf aapke phone par encrypted rehta hai. Device badalne ke liye '
        'encrypted backup file transfer karein.',
        followUps: ['Backup kaise banayein?', 'Kya mera data safe hai?'],
      ),
    ),
    _Intent(
      const ['delete', 'remove', 'hatana', 'delete kaise', 'card delete'],
      const HelpAnswer(
        'Kuch bhi delete karne ke liye:\n\n'
        '• Card: card kholein → delete icon (upar) → confirm karein.\n'
        '• Document: document viewer mein delete option.\n'
        '• Subscription: plan kholein → delete.\n\n'
        'Card delete karne se us se jude subscriptions "Unlinked" ho jate hain — '
        'wo delete nahi hote. Delete ke baad data encrypted database se hamesha ke liye nikal jata hai.',
        followUps: ['Backup kaise banayein?', 'Subscription kaise link karun?'],
      ),
    ),
    _Intent(
      const [
        'auto-lock',
        'autolock',
        'auto lock',
        'background',
        'timeout',
        'khud lock',
        'lock kaise',
      ],
      const HelpAnswer(
        'Locking ke options:\n\n'
        '• "Lock vault now" — More → Settings mein sab se neeche, ya Home ke upar lock icon.\n'
        '• Auto-lock: app background mein jane ke baad 1/2/5/15 minute mein khud lock ho jata hai '
        '(Settings mein choose karein).\n'
        '• Screenshot detect hone par foran lock + 2 minute cooldown (Android 14+).\n\n'
        'Lock hone par database band ho jata hai aur key memory se clear ho jati hai.',
        followUps: [
          'Fingerprint kaam kyun nahi karta?',
          'Screenshot lock kya hai?',
        ],
      ),
    ),
    _Intent(
      const ['thanks', 'shukriya', 'thank', 'good', 'acha', 'great', 'nice'],
      const HelpAnswer(
        'Khushi hui madad karke! Aur koi sawal ho to yahin poochein. '
        'Apna encrypted backup zaroor banate rahein.',
        followUps: ['Backup kaise banayein?'],
      ),
    ),
  ];

  static HelpAnswer answer(String input) {
    final query = ' ${input.toLowerCase().trim()} ';
    if (query.trim().isEmpty) return fallback;
    _Intent? best;
    var bestScore = 0;
    for (final intent in _intents) {
      var score = 0;
      for (final keyword in intent.keywords) {
        if (query.contains(keyword)) {
          score += keyword.contains(' ') ? 3 : 1;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        best = intent;
      }
    }
    if (best == null || bestScore == 0) return fallback;
    return best.answer;
  }
}
