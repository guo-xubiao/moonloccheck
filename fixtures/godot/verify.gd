extends SceneTree
var failures := 0
var checks := 0
func check_value(label: String, actual: String, expected: String):
	checks += 1
	if actual != expected:
		failures += 1
		print("FAIL ", label, " actual=", JSON.stringify(actual), " expected=", JSON.stringify(expected))
	else:
		print("PASS ", label, " value=", JSON.stringify(actual))
func _initialize():
	print("ENGINE ", Engine.get_version_info().string)
	TranslationServer.clear()
	for locale in ["fr", "ru", "zh"]:
		var file = "res://messages." + locale + ".translation"
		var translation = load(file) as Translation
		if translation == null:
			print("FAIL missing resource ", file)
			quit(2)
			return
		TranslationServer.add_translation(translation)
	TranslationServer.set_locale("fr")
	check_value("French context Alphabet", TranslationServer.translate("Letter", "Alphabet"), "Lettre")
	check_value("French context Message", TranslationServer.translate("Letter", "Message"), "Courrier")
	check_value("French custom plural 0", TranslationServer.translate_plural("There is %d coin", "There are %d coins", 0, "Shop"), "%d pièce")
	check_value("French custom plural 2", TranslationServer.translate_plural("There is %d coin", "There are %d coins", 2, "Shop"), "%d pièces")
	check_value("plain key", TranslationServer.translate("Welcome"), "Bienvenue")
	check_value("quoted comma", TranslationServer.translate("Line"), "Bonjour, ami")
	TranslationServer.set_locale("ru")
	for pair in [[1,"%d монета"],[2,"%d монеты"],[5,"%d монет"],[11,"%d монет"]]:
		check_value("Russian plural " + str(pair[0]), TranslationServer.translate_plural("There is %d coin", "There are %d coins", pair[0], "Shop"), pair[1])
	TranslationServer.set_locale("zh")
	check_value("Chinese plural 2", TranslationServer.translate_plural("There is %d coin", "There are %d coins", 2, "Shop"), "%d枚硬币")
	print("RESULT ", checks - failures, "/", checks, " passed")
	quit(1 if failures > 0 else 0)
