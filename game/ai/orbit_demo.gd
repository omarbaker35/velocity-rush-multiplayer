class_name OrbitDemo
extends RefCounted
## Offline ORBIT coach for the demo build. Answers from the same game knowledge as the backend
## prompt, so chat works with no account, email, or server.

static func reply(question: String, personality: String, context: Dictionary = {}) -> String:
	var q := question.strip_edges()
	var arabic := _is_arabic(q)
	var topic := _topic(q.to_lower())
	var body := _answer(topic, arabic, context)
	return _with_tone(body, personality, arabic)


static func _is_arabic(text: String) -> bool:
	for i in text.length():
		var c := text.unicode_at(i)
		if c >= 0x0600 and c <= 0x06FF:
			return true
	return false


static func _topic(q: String) -> String:
	if _has_any(q, ["charge roll", "charge-roll", "rev", "الشحن", "دحرج", "الرول"]):
		return "charge_roll"
	if _has_any(q, ["bolt", "umbra", "character", "who suits", "بولت", "أومبرا", "اومبرا", "شخصية"]):
		return "characters"
	if _has_any(q, ["score", "grade", "points", "نقاط", "تقييم", "السكور"]):
		return "score"
	if _has_any(q, ["neon abyss", "abyss", "laser", " abyss", "الهاوية", "نيون", "ليزر"]):
		return "abyss"
	if _has_any(q, ["solar shores", "shores", "secret", "tunnel", "الشواطئ", "سر", "نفق"]):
		return "shores"
	if _has_any(q, ["control", "jump", "roll", "dash", "overdrive", "button", "أزرار", "تحكم", "قفز"]):
		return "controls"
	if _has_any(q, ["lan", "multiplayer", "host", "room", "أونلاين", "شبكة", "غرفة"]):
		return "multiplayer"
	if _has_any(q, ["hello", "hi", "hey", "مرحبا", "السلام", "اهلا", "أهلا"]):
		return "hello"
	return "general"


static func _has_any(q: String, keys: Array) -> bool:
	for k in keys:
		if q.contains(str(k)):
			return true
	return false


static func _answer(topic: String, arabic: bool, context: Dictionary) -> String:
	var character := str(context.get("character", "bolt"))
	match topic:
		"charge_roll":
			if arabic:
				return "الـ **Charge Roll** خاص بـ **Bolt** فقط.\n- قف تقريباً ثم اضغط **Down**.\n- اضغط **Jump** بسرعة عدة مرات لتشحن السرعة.\n- أفلت **Down** لتنطلق.\nUmbra لا تستطيع تنفيذ هذه الحركة؛ بدلها استخدم **Rift Dash**."
			return "The **Charge Roll** is **Bolt-only**.\n- Stop (or almost stop) and hold **Down**.\n- Tap **Jump** quickly to rev up.\n- Release **Down** to launch at high speed.\nUmbra cannot Charge Roll — use **Rift Dash** instead."
		"characters":
			if arabic:
				var pick := "Bolt" if character != "umbra" else "Umbra"
				return "**Bolt** أسرع في التسارع وأخف، وقدرته **Overdrive Boost**، وهو الوحيد الذي ينفّذ Charge Roll.\n**Umbra** أعلى سرعة قصوى وتحكم أفضل في الهواء، وقدرته **Rift Dash** في 8 اتجاهات.\nحالياً أنت تلعب بـ **%s**. إذا تحب الاندفاع المباشر اختر Bolt، وإذا تحب التحكم والقفزات اختر Umbra." % pick
			var who := "Bolt" if character != "umbra" else "Umbra"
			return "**Bolt** accelerates faster, is lighter, and is the only racer with the **Charge Roll**. Ability: **Overdrive Boost**.\n**Umbra** has a higher top speed and much better air control. Ability: **Rift Dash** in 8 directions.\nYou are currently set to **%s**. Pick Bolt for burst speed, Umbra for air control." % who
		"score":
			if arabic:
				return "النقاط: **100** لكل حلقة، **250** لكل عدو، ومكافأة وقت **100** نقطة لكل ثانية تنهي فيها قبل **1.5×** زمن الـ par.\nفي الأونلاين تحصل أيضاً على **1000** نقطة عن كل متسابق تتفوق عليه.\nالتقييم حسب الوقت مقابل الـ par: **S** حتى 80٪، **A** حتى 100٪، **B** حتى 125٪، **C** حتى 160٪، غير ذلك **D**."
			return "Score is **100** per ring + **250** per enemy + a time bonus of **100** points per second finished under **1.5×** par.\nOnline races also add **1000** points for each racer you beat.\nGrades vs par: **S** ≤ 80%, **A** ≤ 100%, **B** ≤ 125%, **C** ≤ 160%, otherwise **D**."
		"abyss":
			if arabic:
				return "في **Neon Abyss Act 1** الليزرات تعمل وتتوقف. انتظر حتى **ينطفئ الليزر** ثم اعبر.\nاستخدم نقاط التفتيش بعد الممرات الضيقة، وحافظ على سرعتك من غير قفزات عشوائية فوق الفراغ.\nAct 2 أصعب: منصات متحركة وأدق قفزات في اللعبة."
			return "In **Neon Abyss Act 1**, lasers cycle on and off. **Wait for the blink**, then cross.\nUse the checkpoint after the catwalk, and keep your speed without wild jumps over the void.\nAct 2 is the precision stage: moving platforms and the hardest jumps in the game."
		"shores":
			if arabic:
				return "في **Solar Shores**:\n- Act 1 فيه نفق مخفي داخل تل عشبي منخفض في النصف الثاني؛ ادحرجه للداخل لتجد كنز حلقات.\n- Act 2 فيه حافة سرية بجانب السقطة الطويلة مع مسار حلقات.\nالماء يبطئك، والمنحدرات تغيّر سرعتك."
			return "On **Solar Shores**:\n- Act 1 hides a tunnel in a low grassy mound in the second half — roll into it for a ring cache.\n- Act 2 has a secret ledge beside the long drop, with a ring trail.\nWater slows you down, and slopes add or remove speed."
		"controls":
			if arabic:
				return "التحكم الافتراضي: تحرك **A/D**، اقفز **Space**، القدرة **Shift**، الانحناء/الرول **S**، الإيقاف **Esc**.\nالقفز المتغير: أفلت الزر مبكراً لقفزة قصيرة. اضغط Down وأنت تركض للرول الذي يحافظ على السرعة ويضرب الأعداء."
			return "Default controls: move **A/D**, jump **Space**, ability **Shift**, crouch/roll **S**, pause **Esc**.\nJump height is variable — release early for a short hop. Hold **Down** while running to **roll** (keeps speed and hits enemies)."
		"multiplayer":
			if arabic:
				return "اللعب المحلي: **Multiplayer → LAN / LOCAL**. جهاز واحد يضغط **HOST GAME** ويظهر رمز من 4 أحرف، والباقي **JOIN GAME**.\nهذا الوضع لا يحتاج حساباً. الأونلاين عبر السيرفر يحتاج جلسة، لكن الدردشة مع ORBIT تعمل الآن بدون تسجيل."
			return "Local play: **Multiplayer → LAN / LOCAL**. One window presses **HOST GAME** and shows a 4-letter code; others use **JOIN GAME**.\nLAN needs no account. Online ranked play still uses the servers, but ORBIT chat works in this demo with no sign-in."
		"hello":
			if arabic:
				return "أهلاً! أنا **ORBIT**. اسألني عن الحركات، الشخصيات، المراحل، أو طريقة حساب النقاط."
			return "Hey! I'm **ORBIT**. Ask me about moves, characters, stages, or how scoring works."
		_:
			if arabic:
				return "أقدر أساعدك في **Velocity Rush**: Charge Roll، الفرق بين Bolt وUmbra، أسرار Solar Shores، ليزرات Neon Abyss، والنقاط.\nجرّب أحد الاقتراحات تحت، أو اكتب سؤالك مباشرة. هذه نسخة ديمو، لذلك أرد من داخل اللعبة بدون حساب أو إيميل."
			return "I can help with **Velocity Rush**: Charge Roll, Bolt vs Umbra, Solar Shores secrets, Neon Abyss lasers, and scoring.\nTry a suggestion chip, or ask in your own words. This is a demo build, so I answer in-game with no account or email."


static func _with_tone(body: String, personality: String, arabic: bool) -> String:
	match personality:
		"hype":
			return ("يلا يا بطل! " if arabic else "Let's GO, racer! ") + body
		"chill":
			return ("بهدوء: " if arabic else "Easy does it. ") + body
		_:
			return body
