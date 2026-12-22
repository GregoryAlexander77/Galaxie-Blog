/*
	Language (5.35, owner 2026-12-22: "multi-language support", design https://claude.ai/artifact/AizjWVjKYXQK3zDLPdLTPD).

	The words the blog and its emails show, in the reader's language, and dates and numbers written the way that language writes them.

	The words live in JSON files, one per language and area, shipped with Galaxie:

		lang/en/public.json     what readers see: menus, the comment form, search, subscribing
		lang/en/email.json      the emails sent to readers and subscribers
		lang/fr/public.json     ...

	Each file is a flat struct of keys and their text. A key is a dotted name, never the English itself, so a change to the English
	wording doesn't lose the translations. Names in braces are filled in when the text is used, and a text that depends on a count
	has one entry per plural form (CLDR's names: zero, one, two, few, many, other):

		"post.postedOn": "Posted on {date} by {author}",
		"comments.count": { "one": "{count} comment", "other": "{count} comments" }

	A key missing in a language falls back to English, and a key missing in English shows as the key itself, so a half-finished
	translation never breaks a page. Keys that start with an underscore ("_language", "_direction"...) describe the file and are never
	shown.

	The files are read once, at start and after a reinit (load()), never on a request. The request's language is passed in by the
	caller (the address decides it: see the design's "For readers"), not kept in the session, so two tabs in two languages and the
	page cache never mix.

	Dates and numbers are written by Java's own locale formatters (java.time and java.text), which Adobe ColdFusion, Lucee and BoxLang
	all have, so the three print exactly the same thing. The engines' own ls functions differ (BoxLang has them only in its CFML
	compatibility module, and Adobe ColdFusion never writes Arabic digits), so they aren't used here.

	One catch: the JVM's own locale data differs between engines. Adobe ColdFusion starts Java with java.locale.providers=COMPAT (the
	old JRE data), while Lucee and BoxLang use CLDR, so the same language can come out differently (19/12/2026 or 19/12/26, a narrow
	or a plain no-break space). A language file can therefore name its own patterns, which then win on every engine:

		"_format.date.short": "dd/MM/y",  "_format.date.medium": "d MMM y",  "_format.date.long": "d MMMM y",
		"_format.date.full": "EEEE d MMMM y",  "_format.date.monthDay": "d MMM",  "_format.time": "HH:mm"

	Patterns are java.time DateTimeFormatter patterns. They are used only for the file's own language (fr/ for fr and for fr-FR, never
	for fr-CA, which has its own order of things), so en-GB doesn't get the American month-first order of en/. Every no-break space is
	written as U+00A0, which CLDR sometimes writes as the narrow U+202F.

	Plural forms: Java has no public plural rules class, so the CLDR cardinal rules for the languages Galaxie is likely to ship are
	written out below (pluralCategory). A language not listed uses one (exactly 1) and other.
*/
component output="false" hint="The blog's words in each language (lang/<code>/*.json), and dates and numbers written the way each language writes them." {

	variables.defaultLanguage = "en";
	// language code -> { key: text or plural struct }. Swapped in whole by load(), never changed in place, so a request reading it while
	// a reinit loads the files sees either the old set or the new one.
	variables.text = {};
	variables.langRoot = "";
	variables.loadErrors = [];
	// Java Locale objects by language tag, made once each.
	variables.locales = {};
	// DateTimeFormatter objects from the language files' own patterns, by language and kind. Emptied by load().
	variables.formatters = {};
	// What resolveLanguage() made of each language argument it was given ("fr_FR" -> "fr-FR"), and each language's whole set of words
	// with the English (and fr for fr-CA) filled in, made the first time the language is asked for. Both emptied by load().
	variables.resolvedCodes = {};
	variables.merged = {};
	// The blog owner's own wording (5.35, the Languages window's Wording, models/Wording.cfc): language code -> { key: text, or
	// a struct of the plural forms they changed }. Laid over the files in getMerged(), so it wins in its own language, and an
	// owner's English also shows where another language falls back to English. Swapped in whole by setOverrides().
	variables.overrides = {};
	// Which file (public, email) each English key comes from, for the Wording editor.
	variables.keyFiles = {};

	public any function init(string langRoot = "") output="false" {
		if (len(arguments.langRoot)) {
			variables.langRoot = arguments.langRoot;
		} else {
			// models/services/Language.cfc -> the blog's root folder -> lang/
			variables.langRoot = getDirectoryFromPath(getCurrentTemplatePath()) & "../../lang/";
		}
		load();
		return this;
	}

	/* ****************************************************************************************************************
		Loading
	***************************************************************************************************************** */

	public void function load() output="false" hint="Reads every lang/<code>/*.json file. Called by init() and after a reinit." {
		var loaded = {};
		var errors = [];
		var keyFiles = {};
		var languageDirs = "";
		var files = "";
		var code = "";
		var fileText = "";
		var parsed = "";
		var key = "";
		var i = 0;
		var j = 0;

		if (not directoryExists(variables.langRoot)) {
			variables.text = { "#variables.defaultLanguage#": {} };
			variables.loadErrors = ["There is no language folder at #variables.langRoot#."];
			return;
		}

		languageDirs = directoryList(variables.langRoot, false, "query", "", "name asc", "dir");
		for (i = 1; i le languageDirs.recordCount; i++) {
			code = lCase(languageDirs.name[i]);
			if (not isLanguageCode(code)) {
				continue;
			}
			loaded[code] = {};
			files = directoryList(variables.langRoot & languageDirs.name[i], false, "query", "*.json", "name asc", "file");
			for (j = 1; j le files.recordCount; j++) {
				try {
					fileText = fileRead(variables.langRoot & languageDirs.name[i] & "/" & files.name[j], "utf-8");
					// A byte order mark from a Windows editor would stop the JSON from parsing.
					if (len(fileText) and left(fileText, 1) eq chr(65279)) {
						fileText = mid(fileText, 2, len(fileText));
					}
					parsed = deserializeJSON(fileText);
					if (not isStruct(parsed)) {
						arrayAppend(errors, "#code#/#files.name[j]# is not a JSON object.");
						continue;
					}
					for (key in parsed) {
						loaded[code][key] = parsed[key];
						if (code eq variables.defaultLanguage) {
							keyFiles[key] = listFirst(files.name[j], ".");
						}
					}
				} catch (any loadError) {
					arrayAppend(errors, "#code#/#files.name[j]#: #loadError.message#");
				}
			}
		}
		if (not structKeyExists(loaded, variables.defaultLanguage)) {
			loaded[variables.defaultLanguage] = {};
		}
		variables.text = loaded;
		variables.keyFiles = keyFiles;
		variables.formatters = {};
		variables.resolvedCodes = {};
		variables.merged = {};
		variables.loadErrors = errors;
	}

	/* ****************************************************************************************************************
		The owner's wording (5.35): models/Wording.cfc keeps it in the BlogText table and hands it over here.
	***************************************************************************************************************** */

	public void function setOverrides(required struct overrides hint="language code -> { key: text, or { form: text } for a plural text }") output="false" hint="Replaces the owner's wording. Every language's merged text is made again on next use." {
		var cleaned = {};
		var code = "";
		for (code in arguments.overrides) {
			if (len(normalizeCode(code)) and isStruct(arguments.overrides[code])) {
				cleaned[normalizeCode(code)] = arguments.overrides[code];
			}
		}
		variables.overrides = cleaned;
		variables.merged = {};
	}

	public array function getWordingRows(required string language) output="false" hint="Every phrase the owner can change in the language, sorted by key: [{ key, file, forms: [{ form, original, custom, english }] }]. original is Galaxie's text in that language (English when the language has none: english is then true). form is 'text', or the plural form (one, other...)." {
		var code = resolveLanguage(arguments.language);
		var base = listFirst(code, "-");
		var mine = structKeyExists(variables.overrides, code) ? variables.overrides[code] : {};
		var english = variables.text[variables.defaultLanguage];
		var rows = [];
		var key = "";
		var entry = "";
		var fromEnglish = false;
		var forms = [];
		var formName = "";
		var formOrder = ["zero", "one", "two", "few", "many", "other"];
		var keys = structKeyArray(english);
		arraySort(keys, "textnocase");
		for (key in keys) {
			if (left(key, 1) eq "_") {
				continue;
			}
			entry = english[key];
			fromEnglish = true;
			if (code neq variables.defaultLanguage) {
				if (structKeyExists(variables.text, code) and structKeyExists(variables.text[code], key)) {
					entry = variables.text[code][key];
					fromEnglish = false;
				} else if (base neq code and structKeyExists(variables.text, base) and structKeyExists(variables.text[base], key)) {
					entry = variables.text[base][key];
					fromEnglish = false;
				}
			} else {
				fromEnglish = false;
			}
			forms = [];
			if (isStruct(entry)) {
				for (formName in formOrder) {
					if (structKeyExists(entry, formName)) {
						arrayAppend(forms, { "form": formName, "original": entry[formName], "custom": (structKeyExists(mine, key) and isStruct(mine[key]) and structKeyExists(mine[key], formName)) ? mine[key][formName] : "", "english": fromEnglish });
					}
				}
			} else if (isSimpleValue(entry)) {
				arrayAppend(forms, { "form": "text", "original": entry, "custom": (structKeyExists(mine, key) and isSimpleValue(mine[key])) ? mine[key] : "", "english": fromEnglish });
			}
			if (arrayLen(forms)) {
				arrayAppend(rows, { "key": key, "file": structKeyExists(variables.keyFiles, key) ? variables.keyFiles[key] : "public", "forms": forms });
			}
		}
		return rows;
	}

	public string function getCode(required string language) output="false" hint="The language as this service writes it (fr_FR -> fr-FR; no language -> en)." {
		return resolveLanguage(arguments.language);
	}

	public array function getLoadErrors() output="false" hint="Files that couldn't be read at the last load, for the Languages window." {
		return duplicate(variables.loadErrors);
	}

	public array function getLanguages() output="false" hint="The language codes that have text files." {
		var codes = structKeyArray(variables.text);
		arraySort(codes, "textnocase");
		return codes;
	}

	public numeric function getCoverage(required string language) output="false" hint="How much of the English text a language has, from 0 to 100." {
		var english = variables.text[variables.defaultLanguage];
		var code = normalizeCode(arguments.language);
		var total = 0;
		var found = 0;
		var key = "";
		if (not structKeyExists(variables.text, code)) {
			return 0;
		}
		for (key in english) {
			if (left(key, 1) eq "_") {
				continue;
			}
			total++;
			if (structKeyExists(variables.text[code], key)) {
				found++;
			}
		}
		return total ? int(found / total * 100) : 100;
	}

	/* ****************************************************************************************************************
		The words
	***************************************************************************************************************** */

	public string function t(required string key, struct values = {}, string language = "") output="false" hint="The text for key in the language (or English), with {names} filled in from values. A values.count picks the plural form." {
		var code = resolveLanguage(arguments.language);
		var entry = lookup(arguments.key, code);
		var textValue = "";
		var name = "";

		if (isNull(entry)) {
			return arguments.key;
		}
		if (isSimpleValue(entry) and structIsEmpty(arguments.values)) {
			return entry;
		}
		if (isStruct(entry)) {
			textValue = pluralText(entry, structKeyExists(arguments.values, "count") ? arguments.values.count : "", code);
		} else {
			textValue = toString(entry);
		}
		if (find("{", textValue)) {
			for (name in arguments.values) {
				if (isSimpleValue(arguments.values[name])) {
					// Numbers in the text are written the language's way (1 234 in French), unless the caller already formatted them.
					textValue = replaceNoCase(textValue, "{" & name & "}", formatValue(arguments.values[name], code), "all");
				}
			}
		}
		return textValue;
	}

	public boolean function has(required string key, string language = "") output="false" hint="Whether the language itself (not the English fallback) has the key." {
		var code = resolveLanguage(arguments.language);
		return structKeyExists(variables.text, code) and structKeyExists(variables.text[code], arguments.key);
	}

	public struct function getTextFor(required string language, string prefixes = "") output="false" hint="Every key starting with one of prefixes (a list: 'comments.,js.'), or every key, in the language with English filling the gaps: the strings a page's own JavaScript needs, as window.galaxieText." {
		var words = getMerged(resolveLanguage(arguments.language));
		var result = {};
		var key = "";
		var prefix = "";
		for (key in words) {
			if (left(key, 1) eq "_") {
				continue;
			}
			if (not len(arguments.prefixes)) {
				result[key] = words[key];
				continue;
			}
			for (prefix in listToArray(arguments.prefixes)) {
				if (left(key, len(prefix)) eq prefix) {
					result[key] = words[key];
					break;
				}
			}
		}
		return result;
	}

	public struct function getChangedTextFor(required string language, required string prefixes) output="false" hint="As getTextFor(), but only the words that aren't Galaxie's own English: the shop's, bookings' and forms' scripts have that English themselves, so an English page sends none of them (unless the owner reworded one). Keys with .error. in them are only used on the server and are left out." {
		var words = getTextFor(arguments.language, arguments.prefixes);
		var english = variables.text[variables.defaultLanguage];
		var result = {};
		var key = "";
		var pluralForm = "";
		var same = false;
		for (key in words) {
			if (find(".error.", key)) {
				continue;
			}
			same = structKeyExists(english, key) and isStruct(words[key]) eq isStruct(english[key]);
			if (same and isStruct(words[key])) {
				for (pluralForm in words[key]) {
					same = same and structKeyExists(english[key], pluralForm) and compare(words[key][pluralForm], english[key][pluralForm]) eq 0;
				}
			} else if (same) {
				same = compare(words[key], english[key]) eq 0;
			}
			if (not same) {
				result[key] = words[key];
			}
		}
		return result;
	}

	public string function getRegionCode(required string language) output="false" hint="The language with its region (fr -> fr-FR, from the file's own _regions), as Kendo names its language files." {
		var code = resolveLanguage(arguments.language);
		var regions = "";
		if (listLen(code, "-") gt 1) {
			return code;
		}
		regions = structKeyExists(variables.text, code) and structKeyExists(variables.text[code], "_regions") ? variables.text[code]["_regions"] : "";
		return code & "-" & uCase(len(trim(regions)) ? trim(listFirst(regions)) : code);
	}

	public numeric function getFirstDay(required string language) output="false" hint="The day a week starts with, as calendars in JavaScript count them: 0 is Sunday, 1 is Monday." {
		var locale = createObject("java", "java.util.Locale").forLanguageTag(getRegionCode(arguments.language));
		return createObject("java", "java.time.temporal.WeekFields").of(locale).getFirstDayOfWeek().getValue() mod 7;
	}

	public string function getKendoFullDate(required string language) output="false" hint="The file's own pattern for a full date, written Kendo's way (EEEE d MMMM y -> dddd d MMMM yyyy). Empty for English, which Kendo has, and for a language without one." {
		var code = resolveLanguage(arguments.language);
		var pattern = "";
		if (not structKeyExists(variables.text, code)) {
			code = listFirst(code, "-");
		}
		if (code eq variables.defaultLanguage or not structKeyExists(variables.text, code) or not structKeyExists(variables.text[code], "_format.date.full")) {
			return "";
		}
		pattern = replace(variables.text[code]["_format.date.full"], "EEEE", "dddd");
		return reReplace(pattern, "\by\b", "yyyy", "all");
	}

	public string function getDirection(string language = "") output="false" hint="rtl or ltr, for the page's dir attribute." {
		var code = resolveLanguage(arguments.language);
		var base = listFirst(code, "-");
		if (structKeyExists(variables.text, code) and structKeyExists(variables.text[code], "_direction")) {
			return variables.text[code]["_direction"] eq "rtl" ? "rtl" : "ltr";
		}
		// Arabic, Hebrew, Persian, Urdu, Yiddish, Pashto, Sindhi, Kurdish (Sorani), Dhivehi, Uyghur
		return listFindNoCase("ar,he,iw,fa,ur,yi,ps,sd,ckb,dv,ug", base) ? "rtl" : "ltr";
	}

	/* ****************************************************************************************************************
		Dates and numbers
	***************************************************************************************************************** */

	public string function formatDate(required any value, string style = "medium", string language = "") output="false" hint="A date written the language's way. style is short (19/12/2026), medium (19 déc. 2026), long (19 décembre 2026), full (with the weekday) or monthDay (19 déc., no year), or monthYear (décembre 2026)." {
		var localDate = "";
		var formatter = "";
		if (not isDate(arguments.value)) {
			return "";
		}
		localDate = createObject("java", "java.time.LocalDate").of(javaCast("int", year(arguments.value)), javaCast("int", month(arguments.value)), javaCast("int", day(arguments.value)));
		formatter = getFormatter("date." & lCase(arguments.style), arguments.language);
		if (isNull(formatter)) {
			// monthDay (Dec 19, 19 déc.) has no localized form in Java: without the file's own pattern it is the medium date.
			if (arguments.style eq "monthYear") {
				// The month written out and the year: the same order in the languages Java knows, so a pattern is enough.
				formatter = createObject("java", "java.time.format.DateTimeFormatter").ofPattern("MMMM y", getLocaleFor(arguments.language));
			} else {
				formatter = createObject("java", "java.time.format.DateTimeFormatter").ofLocalizedDate(formatStyle(arguments.style eq "monthDay" ? "medium" : arguments.style)).withLocale(getLocaleFor(arguments.language));
			}
		}
		return evenSpaces(formatter.format(localDate));
	}

	public string function formatMonth(required any value, string language = "") output="false" hint="A date's month, short (Dec, déc.), for date badges on cards." {
		var localDate = "";
		if (not isDate(arguments.value)) {
			return "";
		}
		localDate = createObject("java", "java.time.LocalDate").of(javaCast("int", year(arguments.value)), javaCast("int", month(arguments.value)), javaCast("int", 1));
		// MMM, not the stand-alone LLL: the old JRE data Adobe ColdFusion uses writes LLL as a number.
		return evenSpaces(createObject("java", "java.time.format.DateTimeFormatter").ofPattern("MMM", getLocaleFor(arguments.language)).format(localDate));
	}

	public string function formatTime(required any value, string language = "") output="false" hint="A time of day written the language's way (2:05 PM, 14:05)." {
		var localTime = "";
		var formatter = "";
		if (not isDate(arguments.value)) {
			return "";
		}
		localTime = createObject("java", "java.time.LocalTime").of(javaCast("int", hour(arguments.value)), javaCast("int", minute(arguments.value)));
		// SHORT: the longer time styles need a time zone, which a blog's dates don't carry.
		formatter = getFormatter("time", arguments.language);
		if (isNull(formatter)) {
			formatter = createObject("java", "java.time.format.DateTimeFormatter").ofLocalizedTime(formatStyle("short")).withLocale(getLocaleFor(arguments.language));
		}
		return evenSpaces(formatter.format(localTime));
	}

	public string function formatDateTime(required any value, string style = "medium", string language = "") output="false" hint="A date and its time, the language's way." {
		if (not isDate(arguments.value)) {
			return "";
		}
		return t("format.dateAtTime", { date: formatDate(arguments.value, arguments.style, arguments.language), time: formatTime(arguments.value, arguments.language) }, arguments.language);
	}

	public string function formatNumber(required any value, numeric decimals = -1, string language = "") output="false" hint="A number with the language's separators (1,234.5 or 1 234,5). decimals -1 keeps as many as the number has, up to 3." {
		var numberFormat = "";
		if (not isNumeric(arguments.value)) {
			return toString(arguments.value);
		}
		numberFormat = createObject("java", "java.text.NumberFormat").getInstance(getLocaleFor(arguments.language));
		if (arguments.decimals ge 0) {
			numberFormat.setMinimumFractionDigits(javaCast("int", arguments.decimals));
			numberFormat.setMaximumFractionDigits(javaCast("int", arguments.decimals));
		}
		if (arguments.value eq int(arguments.value) and abs(arguments.value) lt 1e15 and arguments.decimals le 0) {
			return evenSpaces(numberFormat.format(javaCast("long", arguments.value)));
		}
		return evenSpaces(numberFormat.format(javaCast("double", arguments.value)));
	}

	public string function formatCurrency(required any value, required string currencyCode, string language = "") output="false" hint="An amount in a currency (USD, EUR), written the language's way: $1,234.50, 1 234,50 €." {
		var currencyFormat = "";
		if (not isNumeric(arguments.value)) {
			return toString(arguments.value);
		}
		currencyFormat = createObject("java", "java.text.NumberFormat").getCurrencyInstance(getLocaleFor(arguments.language));
		try {
			currencyFormat.setCurrency(createObject("java", "java.util.Currency").getInstance(uCase(arguments.currencyCode)));
		} catch (any currencyError) {
			// An unknown code keeps the language's own currency symbol out: just the number.
			return formatNumber(arguments.value, 2, arguments.language) & " " & uCase(arguments.currencyCode);
		}
		return evenSpaces(currencyFormat.format(javaCast("double", arguments.value)));
	}

	public string function getJavaLocaleName(string language = "") output="false" hint="The language as a Java locale name (fr_FR), for setLocale() and og:locale." {
		return getLocaleFor(arguments.language).toString();
	}

	/* ****************************************************************************************************************
		Plural forms (CLDR cardinal rules, https://unicode.org/cldr/charts/latest/supplemental/language_plural_rules.html)
	***************************************************************************************************************** */

	public string function pluralCategory(required any count, string language = "") output="false" hint="zero, one, two, few, many or other, for a whole number in the language." {
		var n = isNumeric(arguments.count) ? abs(arguments.count) : 0;
		var i = int(n);
		var isWhole = (n eq i);
		var mod10 = i mod 10;
		var mod100 = i mod 100;
		var base = listFirst(resolveLanguage(arguments.language), "-");

		switch (base) {
			// No plural forms.
			case "ja": case "zh": case "ko": case "th": case "vi": case "id": case "ms": case "tr":
				return "other";
			// 0 and 1 are singular.
			case "fr":
				if (i eq 0 or i eq 1) return "one";
				if (isWhole and i neq 0 and i mod 1000000 eq 0) return "many";
				return "other";
			case "pt":
				if (i eq 0 or i eq 1) return "one";
				return "other";
			case "ru": case "uk": case "be":
				if (not isWhole) return "other";
				if (mod10 eq 1 and mod100 neq 11) return "one";
				if (mod10 ge 2 and mod10 le 4 and (mod100 lt 12 or mod100 gt 14)) return "few";
				return "many";
			case "pl":
				if (not isWhole) return "other";
				if (i eq 1) return "one";
				if (mod10 ge 2 and mod10 le 4 and (mod100 lt 12 or mod100 gt 14)) return "few";
				return "many";
			case "cs": case "sk":
				if (not isWhole) return "many";
				if (i eq 1) return "one";
				if (i ge 2 and i le 4) return "few";
				return "other";
			case "ar":
				if (not isWhole) return "other";
				if (i eq 0) return "zero";
				if (i eq 1) return "one";
				if (i eq 2) return "two";
				if (mod100 ge 3 and mod100 le 10) return "few";
				if (mod100 ge 11 and mod100 le 99) return "many";
				return "other";
			case "he": case "iw":
				if (not isWhole) return "other";
				if (i eq 1) return "one";
				if (i eq 2) return "two";
				return "other";
			case "es": case "it":
				if (n eq 1) return "one";
				if (isWhole and i neq 0 and i mod 1000000 eq 0) return "many";
				return "other";
			default:
				// English, German, Dutch, the Scandinavian languages and the rest that write "1 thing, 2 things".
				return (n eq 1) ? "one" : "other";
		}
	}

	/* ****************************************************************************************************************
		Private
	***************************************************************************************************************** */

	private any function lookup(required string key, required string code) output="false" {
		var words = getMerged(arguments.code);
		if (structKeyExists(words, arguments.key)) {
			return words[arguments.key];
		}
		return javaCast("null", "");
	}

	private struct function getMerged(required string code) output="false" hint="English, then the base language (fr for fr-CA), then the language itself, as one struct." {
		var words = "";
		var base = "";
		var key = "";
		if (structKeyExists(variables.merged, arguments.code)) {
			return variables.merged[arguments.code];
		}
		words = structCopy(variables.text[variables.defaultLanguage]);
		layOver(words, variables.defaultLanguage);
		base = listFirst(arguments.code, "-");
		if (base neq arguments.code and base neq variables.defaultLanguage and structKeyExists(variables.text, base)) {
			for (key in variables.text[base]) {
				words[key] = variables.text[base][key];
			}
			layOver(words, base);
		}
		if (arguments.code neq variables.defaultLanguage and structKeyExists(variables.text, arguments.code)) {
			for (key in variables.text[arguments.code]) {
				words[key] = variables.text[arguments.code][key];
			}
		}
		if (arguments.code neq variables.defaultLanguage) {
			layOver(words, arguments.code);
		}
		// Made whole, then put in, so another request never sees it half made.
		variables.merged[arguments.code] = words;
		return words;
	}

	private void function layOver(required struct words, required string code) output="false" hint="Puts the owner's wording for the language over words. A plural text keeps the forms the owner didn't change." {
		var mine = "";
		var key = "";
		var formName = "";
		var forms = "";
		if (structIsEmpty(variables.overrides) or not structKeyExists(variables.overrides, arguments.code)) {
			return;
		}
		mine = variables.overrides[arguments.code];
		for (key in mine) {
			if (isStruct(mine[key])) {
				if (not structKeyExists(arguments.words, key) or not isStruct(arguments.words[key])) {
					continue;
				}
				forms = structCopy(arguments.words[key]);
				for (formName in mine[key]) {
					forms[formName] = mine[key][formName];
				}
				arguments.words[key] = forms;
			} else if (structKeyExists(arguments.words, key) and isSimpleValue(arguments.words[key])) {
				arguments.words[key] = mine[key];
			}
		}
	}

	private string function pluralText(required struct forms, required any count, required string code) output="false" {
		var category = "";
		// "zero" is also the wording for exactly 0 in every language that writes one ("No comments yet"), as ICU's =0 is, even where
		// CLDR files 0 under other (English) or one (French).
		if (isNumeric(arguments.count) and arguments.count eq 0 and structKeyExists(arguments.forms, "zero")) {
			return arguments.forms["zero"];
		}
		category = isNumeric(arguments.count) ? pluralCategory(arguments.count, arguments.code) : "other";
		if (structKeyExists(arguments.forms, category)) {
			return arguments.forms[category];
		}
		// A translator who wrote only one and other covers every language that has those two.
		if (category neq "other" and structKeyExists(arguments.forms, "other")) {
			return arguments.forms["other"];
		}
		if (structKeyExists(arguments.forms, "one")) {
			return arguments.forms["one"];
		}
		return "";
	}

	private string function formatValue(required any value, required string code) output="false" {
		// Only plain numbers (counts, view totals) are rewritten. Strings that only look numeric, such as a year or an id inside an
		// address, are passed in already formatted by the caller.
		if (isNumeric(arguments.value) and abs(arguments.value) ge 1000 and reFind("^-?[0-9]+(\.[0-9]+)?$", toString(arguments.value))) {
			return formatNumber(arguments.value, -1, arguments.code);
		}
		return toString(arguments.value);
	}

	private string function resolveLanguage(required string language) output="false" {
		var code = "";
		if (structKeyExists(variables.resolvedCodes, arguments.language)) {
			return variables.resolvedCodes[arguments.language];
		}
		code = normalizeCode(arguments.language);
		// No language, or one that isn't a language code, is the default. A language with no text files still gets its own dates,
		// numbers, plurals and direction; its words fall back to English.
		if (not len(code)) {
			code = variables.defaultLanguage;
		}
		if (structCount(variables.resolvedCodes) lt 500) {
			variables.resolvedCodes[arguments.language] = code;
		}
		return code;
	}

	private string function normalizeCode(required string language) output="false" {
		// fr_FR (a Java locale name, as Blog.BlogLocale holds it) and FR-fr are both fr-FR here. The region is upper case and the
		// language lower case, as BCP 47 writes them.
		var code = trim(replace(arguments.language, "_", "-", "all"));
		if (not len(code) or not isLanguageCode(code)) {
			return "";
		}
		if (listLen(code, "-") ge 2 and len(listGetAt(code, 2, "-")) eq 2) {
			return lCase(listFirst(code, "-")) & "-" & uCase(listGetAt(code, 2, "-"));
		}
		return lCase(code);
	}

	private boolean function isLanguageCode(required string code) output="false" {
		return reFindNoCase("^[a-z]{2,3}(-[a-z0-9]{2,8})*$", arguments.code) gt 0;
	}

	private any function getLocaleFor(required string language) output="false" {
		var code = resolveLanguage(arguments.language);
		if (not structKeyExists(variables.locales, code)) {
			variables.locales[code] = createObject("java", "java.util.Locale").forLanguageTag(code);
		}
		return variables.locales[code];
	}

	public string function formatZoned(required any moment hint="A java ZonedDateTime.", required string pattern hint="The English pattern: a date (EEEE, MMMM d, yyyy; EEEE, MMMM d; EEEE, MMM d, yyyy; EEEE, MMM d; EEE, MMM d; MMM d), a time (h:mm a), z, or some of them together.", string language = "") output="false" hint="A moment in a time zone, as events write it. English keeps the pattern; another language has its date and its time in their places, the way its file writes them (_format.event.*, _format.date.*, _format.time)." {
		var code = resolveLanguage(arguments.language);
		var written = arguments.pattern;
		var date = "";
		var words = "";
		if (listFirst(code, "-") eq "en") {
			return createObject("java", "java.time.format.DateTimeFormatter").ofPattern(written, createObject("java", "java.util.Locale").ENGLISH).format(arguments.moment);
		}
		if (not structKeyExists(variables.text, code)) {
			code = listFirst(code, "-");
		}
		words = variables.text[structKeyExists(variables.text, code) and structKeyExists(variables.text[code], "_format.event.weekdayLong") ? code : variables.defaultLanguage];
		for (date in [["EEEE, MMMM d, yyyy", "_format.date.full"], ["EEEE, MMMM d", "_format.event.weekdayLong"], ["EEEE, MMM d, yyyy", "_format.event.weekdayMediumYear"], ["EEEE, MMM d", "_format.event.weekdayMedium"], ["EEE, MMM d", "_format.event.weekdayShort"], ["MMM d", "_format.date.monthDay"]]) {
			// The longest first, and only one: a pattern has one date.
			if (find(date[1], written)) {
				written = replace(written, date[1], words[date[2]]);
				break;
			}
		}
		written = replace(written, "h:mm a", words["_format.time"]);
		return evenSpaces(createObject("java", "java.time.format.DateTimeFormatter").ofPattern(written, getLocaleFor(arguments.language)).format(arguments.moment));
	}

	private any function getFormatter(required string kind, required string language) output="false" hint="A DateTimeFormatter from the language file's own _format pattern, or null when the file has none." {
		var code = resolveLanguage(arguments.language);
		var patternKey = "_format." & arguments.kind;
		var source = "";
		var cacheKey = code & "|" & arguments.kind;
		if (structKeyExists(variables.formatters, cacheKey)) {
			return variables.formatters[cacheKey];
		}
		if (structKeyExists(variables.text, code) and structKeyExists(variables.text[code], patternKey)) {
			source = variables.text[code][patternKey];
		} else if (find("-", code) and listLen(code, "-") eq 2 and not structKeyExists(variables.text, code)) {
			// fr-FR uses fr/'s patterns only when fr/ says they are for France too (its _region, or no region at all); en-GB never
			// takes en/'s American order unless en/ says so.
			var base = listFirst(code, "-");
			if (structKeyExists(variables.text, base) and structKeyExists(variables.text[base], patternKey)
				and listFindNoCase(variables.text[base]["_regions"] ?: "", listLast(code, "-"))) {
				source = variables.text[base][patternKey];
			}
		}
		if (not len(source)) {
			return javaCast("null", "");
		}
		variables.formatters[cacheKey] = createObject("java", "java.time.format.DateTimeFormatter").ofPattern(source, getLocaleFor(code));
		return variables.formatters[cacheKey];
	}

	private string function evenSpaces(required string formatted) output="false" {
		// CLDR writes a narrow no-break space (U+202F) in some numbers and times, the old JRE data a plain no-break space (U+00A0).
		return replace(arguments.formatted, chr(8239), chr(160), "all");
	}

	private any function formatStyle(required string style) output="false" {
		var styles = createObject("java", "java.time.format.FormatStyle");
		switch (lCase(arguments.style)) {
			case "short": return styles.SHORT;
			case "long": return styles.LONG;
			case "full": return styles.FULL;
			default: return styles.MEDIUM;
		}
	}
}
