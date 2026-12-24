extends SceneTree
## MoonLocCheck engine acceptance: loads imported CSV translations and
## reads them back through TranslationServer. AI-assisted, synthetic text only.
var failures: int = 0
var checks: int = 0

func check(label: String, actual: String, expected: String) -> void:
	checks += 1
	if actual == expected:
		print("PASS ", label, " = ", actual)
	else:
		failures += 1
		printerr("FAIL ", label, " expected=[", expected, "] actual=[", actual, "]")

func load_all(paths: Array) -> void:
	for p in paths:
		var res: Resource = load(p)
		if res == null:
			failures += 1
			printerr("FAIL load ", p)
		else:
			TranslationServer.add_translation(res)
			print("LOADED ", p)

func _init() -> void:
	print("ENGINE ", Engine.get_version_info())
	load_all([
		"res://corpus/valid_basic.en.translation",
		"res://corpus/valid_basic.fr.translation",
		"res://corpus/valid_basic.zh.translation",
		"res://corpus/valid_context.fr.translation",
		"res://corpus/valid_context.zh.translation",
		"res://corpus/valid_plural.fr.translation",
		"res://corpus/valid_plural.ru.translation",
		"res://corpus/valid_plural.zh.translation",
	])
	TranslationServer.set_locale("fr")
	check("fr GREET", tr("GREET"), "Bonjour, {name} !")
	check("fr ONLY_EN empty-cell falls back to en", tr("ONLY_EN"), "Only in English")
	check("fr Letter/Alphabet", tr("Letter", "Alphabet"), "Lettre")
	check("fr Letter/Message", tr("Letter", "Message"), "Courrier")
	check("fr plural n=1", tr_n("There is %d apple", "There are %d apples", 1), "Il y a %d pomme")
	check("fr plural n=2", tr_n("There is %d apple", "There are %d apples", 2), "Il y a %d pommes")
	TranslationServer.set_locale("zh")
	check("zh SCORE", tr("SCORE"), "分数：%d")
	check("zh Letter/Message", tr("Letter", "Message"), "信件")
	check("zh plural n=5", tr_n("There is %d apple", "There are %d apples", 5), "那里有%d个苹果")
	TranslationServer.set_locale("ru")
	check("ru plural n=1", tr_n("There is %d apple", "There are %d apples", 1), "Есть %d яблоко")
	check("ru plural n=2", tr_n("There is %d apple", "There are %d apples", 2), "Есть %d яблока")
	check("ru plural n=5", tr_n("There is %d apple", "There are %d apples", 5), "Есть %d яблок")
	TranslationServer.set_locale("en")
	check("en GREET", tr("GREET"), "Hello, {name}!")
	print("SUMMARY checks=", checks, " failures=", failures)
	quit(1 if failures > 0 else 0)
