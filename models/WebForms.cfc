component displayName="WebForms" output="false" hint="Forms the blog owner builds in the admin site and places in posts and pages (2026-10-13): reading and saving forms and their fields, checking and storing what visitors send, and exporting it. The entities are WebForm, WebFormField and WebFormSubmission (models/entities). Created once as application.webForms in Application.cfc. See doc/aiDraftArticles/eventsAndFormsDesign.cfm, Part 1." {

// 2026-11-21: converted from tags to script (no change in what it does).
//
// Every write is inside a cftransaction: the application sets ormsettings.flushAtRequestEnd = false, so an entity change made
// outside a transaction (without ormFlush) would never reach the database.

public any function init() output="false" {
	// The field types, in the order the form editor offers them.
	variables.fieldTypes = [
		{ type: "text", label: "Text (one line)" },
		{ type: "email", label: "Email address" },
		{ type: "phone", label: "Phone number" },
		{ type: "number", label: "Number" },
		{ type: "textarea", label: "Text (several lines)" },
		{ type: "select", label: "Dropdown" },
		{ type: "radio", label: "Choose one (radio buttons)" },
		{ type: "checkboxes", label: "Choose any (checkboxes)" },
		{ type: "date", label: "Date" },
		{ type: "consent", label: "Consent checkbox (I agree...)" }
	];
	variables.fieldTypeList = "";
	for (local.fieldType in variables.fieldTypes) {
		variables.fieldTypeList = listAppend(variables.fieldTypeList, local.fieldType.type);
	}
	// Field types whose Options column holds the choices, one per line.
	variables.choiceTypes = "select,radio,checkboxes";
	// Field types that are never shown in a public sign-up list.
	variables.privateTypes = "email,phone";
	return this;
}

public array function getFieldTypes() output="false" {
	return duplicate(variables.fieldTypes);
}

public array function getStarterTemplates() output="false" hint="Ready-made starting points for a new form (2026-10-13), offered as 'Start from' in the form editor (admin/adminInterface/webFormDetail.cfm). Nothing is saved until the owner saves the form, and every part can be changed. The RSVP template is a plain form; the RSVP that counts guests and has cancel links comes with Events (see the design doc)." {
	var templates = [];
	arrayAppend(templates, {
		"key": "blank", "name": "Blank form",
		"title": "", "description": "", "buttonLabel": "Send",
		"confirmationMessage": "Thank you. Your form was sent.", "offerSubscribe": false,
		"fields": []
	});
	arrayAppend(templates, {
		"key": "contact", "name": "Contact",
		"title": "Contact", "description": "", "buttonLabel": "Send",
		"confirmationMessage": "Thank you for getting in touch. I'll reply as soon as I can.", "offerSubscribe": false,
		"fields": [
			starterField("Name", "text", true),
			starterField("Email address", "email", true),
			starterField("Subject", "text", false),
			starterField("Message", "textarea", true)
		]
	});
	arrayAppend(templates, {
		"key": "newsletter", "name": "Newsletter signup",
		"title": "Newsletter signup", "description": "Sign up to get the newsletter by email.", "buttonLabel": "Sign up",
		"confirmationMessage": "Thanks for signing up!", "offerSubscribe": false,
		"fields": [
			starterField("First name", "text", false),
			starterField("Email address", "email", true),
			starterField("Agreement", "consent", true, "", "", "I agree to receive emails, and know I can unsubscribe at any time.")
		]
	});
	arrayAppend(templates, {
		"key": "rsvp", "name": "RSVP",
		"title": "RSVP", "description": "Please let us know if you can come.", "buttonLabel": "Send RSVP",
		"confirmationMessage": "Thanks for letting us know!", "offerSubscribe": false,
		"fields": [
			starterField("Name", "text", true),
			starterField("Email address", "email", true),
			starterField("Will you come?", "radio", true, "", "", "Yes, I'll be there#chr(10)#No, I can't make it"),
			starterField("Number of guests", "number", false, "", "Including yourself."),
			starterField("Notes", "textarea", false, "", "Dietary needs, questions or anything else we should know.")
		]
	});
	// Event sign-up (2026-10-15): for an event's RSVP (the Event window). The event card itself asks how many people are coming
	// and how they'll attend, so this form only needs who they are.
	arrayAppend(templates, {
		"key": "eventSignup", "name": "Event sign-up",
		"title": "Sign up", "description": "", "buttonLabel": "Sign me up",
		"confirmationMessage": "You have a place. See you there!", "offerSubscribe": false,
		"fields": [
			starterField("Name", "text", true),
			starterField("Email address", "email", true, "", "Your confirmation and a link to cancel are sent here."),
			starterField("Notes", "textarea", false, "", "Dietary needs, access needs or questions.")
		]
	});
	// Potluck: the dish choice has limits (choice limits, below) so the table doesn't end up with ten desserts.
	var potluckDishes = starterField("What are you bringing?", "radio", true, "", "Full choices can't be picked; please choose another.", "Main dish#chr(10)#Side dish#chr(10)#Salad#chr(10)#Dessert#chr(10)#Bread#chr(10)#Drinks#chr(10)#Plates/cups/utensils");
	potluckDishes["choiceLimits"] = [ "Main dish": 6, "Side dish": 6, "Salad": 4, "Dessert": 4, "Bread": 3, "Drinks": 4, "Plates/cups/utensils": 2 ];
	arrayAppend(templates, {
		"key": "potluck", "name": "Potluck sign-up",
		"title": "Potluck sign-up", "description": "Let us know you're coming and what you'll bring.", "buttonLabel": "Sign me up",
		"confirmationMessage": "Thanks! See you there.", "offerSubscribe": false,
		"fields": [
			starterField("Name", "text", true),
			starterField("Email address", "email", true),
			starterField("How many are coming?", "number", false, "", "Including yourself."),
			potluckDishes,
			starterField("What's the dish?", "text", false, "eg. Mom's lasagna"),
			starterField("About how many does it serve?", "number", false),
			starterField("Dietary notes", "checkboxes", false, "", "", "Vegetarian#chr(10)#Vegan#chr(10)#Gluten-free#chr(10)#Contains nuts#chr(10)#Contains dairy"),
			starterField("Anything else?", "textarea", false)
		]
	});
	// More everyday forms (2026-10-17, owner): ready to use as they are, so someone new picks one and only adjusts it.
	arrayAppend(templates, {
		"key": "quote", "name": "Request a quote",
		"title": "Request a quote", "description": "Tell me what you need and I'll get back to you with a price.", "buttonLabel": "Send request",
		"confirmationMessage": "Thanks! I'll be in touch with a quote soon.", "offerSubscribe": false,
		"fields": [
			starterField("Name", "text", true),
			starterField("Email address", "email", true),
			starterField("Phone", "phone", false, "", "If you'd like a call back."),
			starterField("What do you need?", "textarea", true, "", "The more detail, the better the quote."),
			starterField("Budget", "select", false, "", "", "Not sure yet#chr(10)#Under $500#chr(10)#$500 - $1,000#chr(10)#$1,000 - $5,000#chr(10)#Over $5,000"),
			starterField("When do you need it?", "date", false)
		]
	});
	arrayAppend(templates, {
		"key": "feedback", "name": "Feedback",
		"title": "Feedback", "description": "How are we doing? Your answers help us get better.", "buttonLabel": "Send feedback",
		"confirmationMessage": "Thank you for your feedback!", "offerSubscribe": false,
		"fields": [
			starterField("How would you rate your experience?", "radio", true, "", "", "Excellent#chr(10)#Good#chr(10)#Fair#chr(10)#Poor"),
			starterField("What did you like?", "textarea", false),
			starterField("What could be better?", "textarea", false),
			starterField("Name", "text", false, "", "Optional."),
			starterField("Email address", "email", false, "", "Optional, if you'd like a reply.")
		]
	});
	arrayAppend(templates, {
		"key": "testimonial", "name": "Testimonial",
		"title": "Share your experience", "description": "I'd love to hear how it went. With your permission, I may share your words on this site.", "buttonLabel": "Send",
		"confirmationMessage": "Thank you for taking the time to share this!", "offerSubscribe": false,
		"fields": [
			starterField("Name", "text", true, "", "As you'd like it shown."),
			starterField("Email address", "email", true, "", "Your email address is never shown to the public."),
			starterField("Your town or role", "text", false, "eg. Seattle, or Small business owner"),
			starterField("Your experience", "textarea", true),
			starterField("Permission", "consent", true, "", "", "You may publish my words and name on this site.")
		]
	});
	// Petition (2026-11-19, owner): everyone who signs is counted on the page, and only the people who check "List my name"
	// are listed, by name and town. The optional consent box marked public is what does it (see renderPublicListHtml).
	arrayAppend(templates, {
		"key": "petition", "name": "Petition",
		"title": "Sign the petition", "description": "Add your name to show your support.", "buttonLabel": "Sign the petition",
		"confirmationMessage": "Thank you for signing!", "offerSubscribe": false,
		"fields": [
			starterField("Name", "text", true),
			starterField("Email address", "email", true, "", "Your email address is never shown to the public."),
			starterField("City or town", "text", false),
			starterField("Why are you signing?", "textarea", false, "", "Optional. Only the organizers see this."),
			starterField("List my name", "consent", false, "", "", "Show my name and town on the list of people who signed.")
		]
	});
	arrayAppend(templates, {
		"key": "volunteer", "name": "Volunteer sign-up",
		"title": "Volunteer", "description": "Thank you for offering to help! Let us know how and when.", "buttonLabel": "Sign me up",
		"confirmationMessage": "Thank you! We'll be in touch.", "offerSubscribe": false,
		"fields": [
			starterField("Name", "text", true),
			starterField("Email address", "email", true),
			starterField("Phone", "phone", false),
			starterField("How would you like to help?", "checkboxes", true, "", "", "Setting up#chr(10)#Welcoming people#chr(10)#Food and drinks#chr(10)#Cleaning up#chr(10)#Wherever I'm needed"),
			starterField("When are you available?", "checkboxes", false, "", "", "Weekdays#chr(10)#Weekday evenings#chr(10)#Weekends"),
			starterField("Anything else?", "textarea", false)
		]
	});
	arrayAppend(templates, {
		"key": "registration", "name": "Class or workshop registration",
		"title": "Register", "description": "Save your place, and tell us a little about yourself.", "buttonLabel": "Register",
		"confirmationMessage": "You're registered! You'll hear from us before it starts.", "offerSubscribe": false,
		"fields": [
			starterField("Name", "text", true),
			starterField("Email address", "email", true),
			starterField("Phone", "phone", false),
			starterField("Your experience", "radio", false, "", "", "New to this#chr(10)#Some experience#chr(10)#Experienced"),
			starterField("Anything we should know?", "textarea", false, "", "Access needs, allergies or questions.")
		]
	});
	arrayAppend(templates, {
		"key": "support", "name": "Help request",
		"title": "Get help", "description": "Tell us what's going on and we'll help as soon as we can.", "buttonLabel": "Send",
		"confirmationMessage": "Thanks, we've got your request and will reply soon.", "offerSubscribe": false,
		"fields": [
			starterField("Name", "text", true),
			starterField("Email address", "email", true),
			starterField("Subject", "text", true),
			starterField("What happened?", "textarea", true, "", "What you did, what you expected, and what happened instead."),
			starterField("How urgent is it?", "radio", false, "", "", "Not urgent#chr(10)#Soon, please#chr(10)#Urgent")
		]
	});
	arrayAppend(templates, {
		"key": "guestPost", "name": "Guest post idea",
		"title": "Write for us", "description": "Have an idea for a guest post? Tell us about it.", "buttonLabel": "Send idea",
		"confirmationMessage": "Thanks for your idea! We'll read it and get back to you.", "offerSubscribe": false,
		"fields": [
			starterField("Name", "text", true),
			starterField("Email address", "email", true),
			starterField("Your website", "text", false, "https://"),
			starterField("Proposed title", "text", true),
			starterField("What it's about", "textarea", true, "", "A few sentences is plenty."),
			starterField("Original work", "consent", true, "", "", "This is my own original work and hasn't been published elsewhere.")
		]
	});
	arrayAppend(templates, {
		"key": "waitlist", "name": "Waitlist",
		"title": "Join the waitlist", "description": "Be the first to know when it's available.", "buttonLabel": "Join",
		"confirmationMessage": "You're on the list! We'll email you as soon as it's ready.", "offerSubscribe": false,
		"fields": [
			starterField("Name", "text", false),
			starterField("Email address", "email", true),
			starterField("Interested in", "text", false, "", "What would you like to hear about?"),
			starterField("Agreement", "consent", true, "", "", "I agree to be emailed about this, and know I can ask to be removed at any time.")
		]
	});
	// Booking request and Newsletter with interests (owner, 2026-10-20). A booking request is a plain form - the owner replies to
	// set the time; the calendar that takes bookings itself is Bookings.
	arrayAppend(templates, {
		"key": "bookingRequest", "name": "Booking request",
		"title": "Request a booking", "description": "Tell us when suits you and we'll confirm the time.", "buttonLabel": "Send request",
		"confirmationMessage": "Thanks! We'll be in touch to confirm your booking.", "offerSubscribe": false,
		"fields": [
			starterField("Name", "text", true),
			starterField("Email address", "email", true),
			starterField("Phone", "phone", false, "", "In case we need to reach you quickly."),
			starterField("Preferred date", "date", true),
			starterField("Preferred time", "select", false, "", "", "Morning#chr(10)#Afternoon#chr(10)#Evening#chr(10)#Any time"),
			starterField("What is it for?", "textarea", false)
		]
	});
	arrayAppend(templates, {
		"key": "newsletterInterests", "name": "Newsletter with interests",
		"title": "Newsletter signup", "description": "Choose what you'd like to hear about.", "buttonLabel": "Sign up",
		"confirmationMessage": "Thanks for signing up!", "offerSubscribe": false,
		"fields": [
			starterField("First name", "text", false),
			starterField("Email address", "email", true),
			starterField("I'd like to hear about", "checkboxes", false, "", "", "New posts#chr(10)#Events#chr(10)#News and updates#chr(10)#Offers"),
			starterField("Agreement", "consent", true, "", "", "I agree to receive emails, and know I can unsubscribe at any time.")
		]
	});
	// On the site: every template starts private (no public list, form only), except RSVP and Potluck, which show who's
	// coming / who's bringing what. Email and phone are never public.
	for (local.starter in templates) {
		local.starter["publicList"] = false;
		local.starter["showOnMode"] = "form";
		local.starter["sendAccess"] = "";
		if (local.starter.key eq "rsvp") {
			markStarterPublic(local.starter, "Name,Will you come?,Number of guests");
		} else if (local.starter.key eq "potluck") {
			markStarterPublic(local.starter, "Name,How many are coming?,What are you bringing?,What's the dish?");
		} else if (local.starter.key eq "petition") {
			markStarterPublic(local.starter, "Name,City or town,List my name");
		}
	}
	return templates;
}

private void function markStarterPublic(required struct starter, required string labels) output="false" hint="Turns on a starter template's public sign-up list (form and list on the posts it's shown on) with the fields given by label." {
	var field = "";
	arguments.starter["publicList"] = true;
	arguments.starter["showOnMode"] = "formAndList";
	for (field in arguments.starter.fields) {
		if (listFind(arguments.labels, field.label)) {
			field["showPublic"] = true;
		}
	}
}

// ********************************************************************************************************************
	// Ready-made forms (2026-10-17, owner: "my customers are not tech at all"): every starter can be placed in a post, a page or a
	// scene straight away, as it is - no form editor. Picking one makes a form from it then (so the Forms window only lists forms
	// that are on the site), which can be changed later with Edit this form. 2026-10-20 (owner: "a copy for each use"): every pick
	// makes its own copy - Contact, Contact 2... - so changing the form in one place never changes another; a form already made
	// is reused by picking it under Your forms. Replies go to the blog's email address and the spam check is on, the saveForm
	// defaults.
// *********************************************************************************************************************

public array function getReadyMadeChoices() output="false" hint="The ready-made forms Insert Form and a scene's Form section offer: every starter except the blank form and the event sign-up form (events make their own). Each is always offered; picking one makes a new copy. [{ key, name, description, publicList }]." {
	var choices = [];
	var starter = {};
	for (starter in getStarterTemplates()) {
		if (listFindNoCase("blank,eventSignup", starter.key)) {continue;}
		arrayAppend(choices, { "key": starter.key, "name": starter.name, "description": starter.description, "publicList": structKeyExists(starter, "publicList") and isTrue(starter.publicList) });
	}
	return choices;
}

public struct function useReadyMade(required string key, string usedFor="" hint="The post, page or scene it's for.") output="false" hint="A new form made from a ready-made choice - its own copy, named after where it's used so it's easy to tell apart in Forms and in the emails: Contact (About us). A name already taken gets a number: Contact (About us) 2. Visitors don't see the name. Returns { success, webFormId, alias, title, publicList, errors[] }." {
	var result = { success: false, webFormId: 0, alias: "", title: "", publicList: false, errors: [] };
	var formId = 0;
	var starter = {};
	var saved = {};
	var made = {};
	var titles = {};
	var existing = {};
	var number = 1;
	var title = "";
	for (existing in getForms()) {
		titles[lCase(trim(existing.title))] = true;
	}
	for (starter in getStarterTemplates()) {
		if (starter.key eq arguments.key and not listFindNoCase("blank,eventSignup", starter.key)) {
			title = len(trim(starter.title)) ? trim(starter.title) : starter.name;
			if (len(trim(arguments.usedFor))) {title = title & " (" & left(trim(arguments.usedFor), 80) & ")";}
			while (structKeyExists(titles, lCase(number gt 1 ? title & ' ' & number : title))) {
				number++;
			}
			starter["title"] = number gt 1 ? title & " " & number : title;
			starter["webFormId"] = 0;
			starter["active"] = true;
			saved = saveForm(starter);
			if (saved.success) {
				formId = saved.webFormId;
			} else {
				result.errors = saved.errors;
			}
			break;
		}
	}
	if (formId gt 0) {
		made = getForm(webFormId = formId);
		if (not structIsEmpty(made)) {
			result = { success: true, webFormId: formId, alias: made.alias, title: made.title, publicList: made.publicList, errors: [] };
		}
	} else if (not arrayLen(result.errors)) {
		arrayAppend(result.errors, "That ready-made form isn't available.");
	}
	return result;
}

public struct function getQuickEdit(required numeric webFormId) output="false" hint="What the scene editor's quick edit shows (2026-10-20, owner: non-technical owners shouldn't need the form editor): the words above the form, the button, where answers go and each question's label and whether it must be answered. Empty when there's no such form." {
	var data = getForm(webFormId = arguments.webFormId);
	var result = {};
	var field = {};
	if (structIsEmpty(data)) {return result;}
	result = { "webFormId": data.webFormId, "title": data.title, "description": data.description, "buttonLabel": data.buttonLabel,
		"notifyEmails": data.notifyEmails, "blogEmail": application.BlogDbObj.getBlogEmail() ?: "", "fields": [] };
	for (field in data.fields) {
		arrayAppend(result.fields, { "webFormFieldId": field.webFormFieldId, "label": field.label, "fieldType": field.fieldType, "required": field.required ? true : false });
	}
	return result;
}

public struct function saveQuickEdit(required numeric webFormId, required string description, required string buttonLabel, required string notifyEmails, required array fields hint="[{ webFormFieldId, label, required }] in the order to keep.") output="false" hint="Saves the scene editor's quick edit: changes only what it shows - the words above the form, the button label, where answers go, and each question's label and must-answer switch; a question left out is removed. Everything else (choices, limits, the posts it's shown on, the public list) stays as it was. Returns saveForm's result." {
	var data = getForm(webFormId = arguments.webFormId);
	var byId = {};
	var kept = [];
	var field = {};
	var change = {};
	var post = {};
	if (structIsEmpty(data)) {
		return { success: false, webFormId: 0, errors: ["That form isn't there any more."], changedPostIds: [] };
	}
	for (field in data.fields) {byId[field.webFormFieldId] = field;}
	for (change in arguments.fields) {
		if (isStruct(change) and structKeyExists(change, "webFormFieldId") and structKeyExists(byId, change.webFormFieldId)) {
			field = byId[change.webFormFieldId];
			if (len(trim(change.label ?: ""))) {field.label = left(trim(change.label), 250);}
			field.required = isTrue(change.required ?: false);
			arrayAppend(kept, field);
		}
	}
	data.fields = kept;
	data.description = arguments.description;
	data.buttonLabel = arguments.buttonLabel;
	data.notifyEmails = arguments.notifyEmails;
	// saveForm takes the posts it's shown on as ids; without them it would take the form off those posts.
	data.showOnPostIds = [];
	for (post in data.showOnPosts) {arrayAppend(data.showOnPostIds, post.postId);}
	return saveForm(data);
}

private struct function starterField(required string label, required string fieldType, required boolean required, string placeholder="", string helpText="", string options="") output="false" hint="One field of a starter template, in the shape the form editor uses." {
	return { "webFormFieldId": 0, "label": arguments.label, "fieldType": arguments.fieldType, "required": arguments.required,
		"placeholder": arguments.placeholder, "helpText": arguments.helpText, "options": arguments.options, "choiceLimits": {}, "showPublic": false };
}

// ********************************************************************************************************************
	// Reading
// *********************************************************************************************************************

public array function getForms() output="false" hint="Every form of this blog, newest first, with its number of fields and submissions." {
	var data = queryExecute("
		SELECT f.WebFormId, f.Title, f.Alias, CASE WHEN f.Active = #application.sqlTrue# THEN 1 ELSE 0 END AS Active,
			CASE WHEN f.PublicList = #application.sqlTrue# THEN 1 ELSE 0 END AS PublicList, f.Created,
			(SELECT COUNT(*) FROM WebFormField ff WHERE ff.WebFormRef = f.WebFormId) AS FieldCount,
			(SELECT COUNT(*) FROM WebFormSubmission fs WHERE fs.WebFormRef = f.WebFormId) AS SubmissionCount,
			(SELECT MAX(fs.Created) FROM WebFormSubmission fs WHERE fs.WebFormRef = f.WebFormId) AS LastSubmission
		FROM WebForm f
		WHERE f.BlogRef = :blogId
		ORDER BY f.Created DESC, f.WebFormId DESC
	", { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } });
	var forms = [];
	cfloop(query="data") {
		arrayAppend(forms, {
			webFormId: data.WebFormId,
			title: data.Title,
			alias: data.Alias,
			active: data.Active eq 1,
			publicList: data.PublicList eq 1,
			created: data.Created,
			fieldCount: data.FieldCount,
			submissionCount: data.SubmissionCount,
			lastSubmission: data.LastSubmission
		});
	}
	return forms;
}

public struct function getForm(webFormId="", string alias="") output="false" hint="One form and its fields in order, by id or by alias. Returns an empty struct when there is no such form on this blog." {
	var formEntity = "";
	var found = [];
	var fieldEntities = [];
	var fieldEntity = "";
	var result = {};
	if (isNumeric(arguments.webFormId) and arguments.webFormId gt 0) {
		found = ormExecuteQuery("FROM WebForm WHERE WebFormId = :id AND BlogRef = :blogId", { id = javacast("int", arguments.webFormId), blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	} else if (len(trim(arguments.alias))) {
		found = ormExecuteQuery("FROM WebForm WHERE Alias = :alias AND BlogRef = :blogId", { alias = trim(arguments.alias), blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	}
	if (not arrayLen(found)) {
		return result;
	}
	formEntity = found[1];
	result = {
		webFormId: formEntity.getWebFormId(),
		title: valueOrEmpty(formEntity.getTitle()),
		alias: valueOrEmpty(formEntity.getAlias()),
		description: valueOrEmpty(formEntity.getDescription()),
		buttonLabel: valueOrEmpty(formEntity.getButtonLabel()),
		confirmationMessage: valueOrEmpty(formEntity.getConfirmationMessage()),
		confirmationUrl: valueOrEmpty(formEntity.getConfirmationUrl()),
		notifyEmails: valueOrEmpty(formEntity.getNotifyEmails()),
		offerSubscribe: isTrue(formEntity.getOfferSubscribe()),
		requireCaptcha: isTrue(formEntity.getRequireCaptcha(), true),
		active: isTrue(formEntity.getActive(), true),
		publicList: isTrue(formEntity.getPublicList()),
		showOnMode: valueOrEmpty(formEntity.getShowOnMode()),
		sendAccess: valueOrEmpty(formEntity.getSendAccess()) eq "members" ? "members" : "",
		showOnPosts: [],
		fields: []
	};
	// A list needs the privacy switch; anything else unknown (or NULL on an older row) means just the form.
	if (not listFind("form,formAndList,list", result.showOnMode) or not result.publicList) {
		result.showOnMode = "form";
	}
	result.showOnPosts = getShowOnPosts(result.webFormId);
	fieldEntities = ormExecuteQuery("FROM WebFormField WHERE WebFormRef = :id ORDER BY SortOrder, WebFormFieldId", { id = javacast("int", result.webFormId) });
	for (fieldEntity in fieldEntities) {
		arrayAppend(result.fields, {
			webFormFieldId: fieldEntity.getWebFormFieldId(),
			label: valueOrEmpty(fieldEntity.getLabel()),
			fieldName: valueOrEmpty(fieldEntity.getFieldName()),
			fieldType: valueOrEmpty(fieldEntity.getFieldType()),
			required: isTrue(fieldEntity.getRequired()),
			placeholder: valueOrEmpty(fieldEntity.getPlaceholder()),
			helpText: valueOrEmpty(fieldEntity.getHelpText()),
			options: valueOrEmpty(fieldEntity.getOptions()),
			choices: listToArray(replace(valueOrEmpty(fieldEntity.getOptions()), chr(13), "", "all"), chr(10), false)
		});
		result.fields[arrayLen(result.fields)].showPublic = isTrue(fieldEntity.getShowPublic()) and not listFindNoCase(variables.privateTypes, result.fields[arrayLen(result.fields)].fieldType);
		result.fields[arrayLen(result.fields)].choiceLimits = parseChoiceLimits(valueOrEmpty(fieldEntity.getChoiceLimits()), result.fields[arrayLen(result.fields)].fieldType, result.fields[arrayLen(result.fields)].choices);
	}
	return result;
}

// ********************************************************************************************************************
	// Saving a form (admin)
// *********************************************************************************************************************

public struct function saveForm(required struct formData hint="webFormId (0 or empty = new), title, description, buttonLabel, confirmationMessage, confirmationUrl, notifyEmails, offerSubscribe, requireCaptcha, active, fields: [ { webFormFieldId, label, fieldType, required, placeholder, helpText, options } ]") output="false" hint="Creates or updates a form and replaces its fields with the ones given, in that order. Returns { success, webFormId, errors[] }." {
	var result = { success: false, webFormId: 0, errors: [], changedPostIds: [] };
	var data = arguments.formData;
	var publicList = isTrue(structKeyExists(data, "publicList") ? data.publicList : false);
	// Show on: only this blog's posts that exist and aren't deleted are kept.
	var showOnPostIds = existingPostIds(structKeyExists(data, "showOnPostIds") and isArray(data.showOnPostIds) ? data.showOnPostIds : []);
	var oldPlacement = "";
	var placement = "";
	var placementPostId = 0;
	var title = trim(structKeyExists(data, "title") ? data.title : "");
	var fields = structKeyExists(data, "fields") and isArray(data.fields) ? data.fields : [];
	var formEntity = "";
	var existing = [];
	var keptFieldIds = {};
	var usedNames = {};
	var field = "";
	var fieldEntity = "";
	var fieldName = "";
	var position = 0;
	var oldField = "";
	var isNew = not (structKeyExists(data, "webFormId") and isNumeric(data.webFormId) and data.webFormId gt 0);

	// Check everything first, so nothing is saved when something is wrong.
	if (not len(title)) {
		arrayAppend(result.errors, "The form needs a title.");
	}
	if (not arrayLen(fields)) {
		arrayAppend(result.errors, "The form needs at least one field.");
	}
	for (field in fields) {
		position = position + 1;
		if (not structKeyExists(field, "label") or not len(trim(field.label))) {
			arrayAppend(result.errors, "Field #position# needs a label.");
		}
		if (not structKeyExists(field, "fieldType") or not listFindNoCase(variables.fieldTypeList, field.fieldType)) {
			arrayAppend(result.errors, "Field #position# has an unknown type.");
		} else if (listFindNoCase(variables.choiceTypes, field.fieldType) and not arrayLen(listToArray(replace(structKeyExists(field, "options") ? field.options : "", chr(13), "", "all"), chr(10), false))) {
			arrayAppend(result.errors, "Field #position# (#encodeForHtml(field.label)#) needs at least one choice, one per line.");
		}
	}
	if (structKeyExists(data, "notifyEmails") and len(trim(data.notifyEmails))) {
		for (fieldName in listToArray(data.notifyEmails)) {
			if (not isValid("email", trim(fieldName))) {
				arrayAppend(result.errors, "#encodeForHtml(trim(fieldName))# is not a valid email address.");
			}
		}
	}
	if (structKeyExists(data, "confirmationUrl") and len(trim(data.confirmationUrl)) and not reFindNoCase("^(https?://|/)", trim(data.confirmationUrl))) {
		arrayAppend(result.errors, "The page to go to after sending must start with http://, https:// or /.");
	}
	if (arrayLen(result.errors)) {
		return result;
	}

	// An existing form is looked up before the transaction starts, so a missing one returns without opening it.
	if (not isNew) {
		existing = ormExecuteQuery("FROM WebForm WHERE WebFormId = :id AND BlogRef = :blogId", { id = javacast("int", data.webFormId), blogId = javacast("int", application.BlogDbObj.getBlogId()) });
		if (not arrayLen(existing)) {
			arrayAppend(result.errors, "That form no longer exists.");
			return result;
		}
	}

	transaction {
		if (isNew) {
			formEntity = entityNew("WebForm");
			formEntity.setBlogRef(application.BlogDbObj.getBlogId());
			// The alias is made once, from the title, and stays the same when the title changes, so posts that use it keep working.
			formEntity.setAlias(makeUniqueAlias(title));
			formEntity.setCreated(now());
		} else {
			formEntity = existing[1];
		}
		formEntity.setTitle(left(title, 125));
		formEntity.setDescription(left(trim(structKeyExists(data, "description") ? data.description : ""), 1000));
		formEntity.setButtonLabel(left(len(trim(structKeyExists(data, "buttonLabel") ? data.buttonLabel : "")) ? trim(data.buttonLabel) : "Send", 50));
		formEntity.setConfirmationMessage(left(len(trim(structKeyExists(data, "confirmationMessage") ? data.confirmationMessage : "")) ? trim(data.confirmationMessage) : "Thank you. Your form was sent.", 2000));
		formEntity.setConfirmationUrl(left(trim(structKeyExists(data, "confirmationUrl") ? data.confirmationUrl : ""), 500));
		formEntity.setNotifyEmails(left(reReplace(trim(structKeyExists(data, "notifyEmails") ? data.notifyEmails : ""), "\s*,\s*", ",", "all"), 1000));
		formEntity.setOfferSubscribe(isTrue(structKeyExists(data, "offerSubscribe") ? data.offerSubscribe : false));
		formEntity.setRequireCaptcha(isTrue(structKeyExists(data, "requireCaptcha") ? data.requireCaptcha : true, true));
		formEntity.setActive(isTrue(structKeyExists(data, "active") ? data.active : true, true));
		// On the site: a list can only be shown with the privacy switch on.
		formEntity.setPublicList(publicList);
		formEntity.setShowOnMode(publicList and structKeyExists(data, "showOnMode") and listFind("formAndList,list", data.showOnMode) ? data.showOnMode : "form");
		// Who can send it: only changed when the save says, so a save from somewhere that doesn't know about it leaves it be.
		if (structKeyExists(data, "sendAccess")) {
			formEntity.setSendAccess(data.sendAccess eq "members" ? "members" : "");
		} else if (isNew) {
			formEntity.setSendAccess("");
		}
		formEntity.setDate(now());
		entitySave(formEntity);

		// Fields: update the ones that came back with their id (keeping their FieldName, so old submissions still line up),
		// add new ones, and remove the ones that were taken out.
		position = 0;
		for (oldField in ormExecuteQuery('FROM WebFormField WHERE WebFormRef = :id', { id = javacast('int', formEntity.getWebFormId()) })) {
			usedNames[lCase(valueOrEmpty(oldField.getFieldName()))] = oldField.getWebFormFieldId();
		}
		for (field in fields) {
			position = position + 1;
			fieldEntity = "";
			if (structKeyExists(field, "webFormFieldId") and isNumeric(field.webFormFieldId) and field.webFormFieldId gt 0) {
				existing = ormExecuteQuery("FROM WebFormField WHERE WebFormFieldId = :id AND WebFormRef = :formId", { id = javacast("int", field.webFormFieldId), formId = javacast("int", formEntity.getWebFormId()) });
				if (arrayLen(existing)) {
					fieldEntity = existing[1];
				}
			}
			if (not isObject(fieldEntity)) {
				fieldEntity = entityNew("WebFormField");
				fieldEntity.setWebFormRef(formEntity.getWebFormId());
				fieldName = makeFieldName(field.label, usedNames);
				usedNames[fieldName] = 0;
				fieldEntity.setFieldName(fieldName);
			}
			fieldEntity.setLabel(left(trim(field.label), 255));
			fieldEntity.setFieldType(lCase(field.fieldType));
			fieldEntity.setRequired(isTrue(structKeyExists(field, "required") ? field.required : false));
			fieldEntity.setPlaceholder(left(trim(structKeyExists(field, "placeholder") ? field.placeholder : ""), 255));
			fieldEntity.setHelpText(left(trim(structKeyExists(field, "helpText") ? field.helpText : ""), 500));
			fieldEntity.setOptions(left(trim(replace(structKeyExists(field, "options") ? field.options : "", chr(13), "", "all")), 2000));
			// Choice limits: kept only for the field's current choices, as whole numbers of at least 1.
			fieldEntity.setChoiceLimits(serializeChoiceLimits(structKeyExists(field, "choiceLimits") ? field.choiceLimits : {}, lCase(field.fieldType), listToArray(replace(fieldEntity.getOptions(), chr(13), "", "all"), chr(10), false)));
			fieldEntity.setShowPublic(isTrue(structKeyExists(field, "showPublic") ? field.showPublic : false) and not listFindNoCase(variables.privateTypes, field.fieldType));
			fieldEntity.setSortOrder(position * 10);
			fieldEntity.setDate(now());
			entitySave(fieldEntity);
			keptFieldIds[fieldEntity.getWebFormFieldId()] = true;
		}
		for (oldField in ormExecuteQuery('FROM WebFormField WHERE WebFormRef = :id', { id = javacast('int', formEntity.getWebFormId()) })) {
			if (not structKeyExists(keptFieldIds, oldField.getWebFormFieldId())) {
				entityDelete(oldField);
			}
		}

		// Show on: replace the posts this form is assigned to. The posts it leaves and joins both change, so both are returned
		// for the caller to clear from the page cache.
		for (oldPlacement in ormExecuteQuery('FROM WebFormPost WHERE WebFormRef = :id', { id = javacast('int', formEntity.getWebFormId()) })) {
			arrayAppend(result.changedPostIds, oldPlacement.getPostRef());
			entityDelete(oldPlacement);
		}
		for (placementPostId in showOnPostIds) {
			placement = entityNew("WebFormPost");
			placement.setWebFormRef(formEntity.getWebFormId());
			placement.setPostRef(placementPostId);
			placement.setDate(now());
			entitySave(placement);
			arrayAppend(result.changedPostIds, placementPostId);
		}
	}

	result.success = true;
	result.webFormId = formEntity.getWebFormId();
	return result;
}

public boolean function deleteForm(required numeric webFormId) output="false" hint="Deletes a form, its fields and every submission it received." {
	var found = ormExecuteQuery("FROM WebForm WHERE WebFormId = :id AND BlogRef = :blogId", { id = javacast("int", arguments.webFormId), blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	if (not arrayLen(found)) {
		return false;
	}
	transaction {
		ormExecuteQuery("DELETE FROM WebFormSubmission WHERE WebFormRef = :id", { id = javacast("int", arguments.webFormId) });
		ormExecuteQuery("DELETE FROM WebFormField WHERE WebFormRef = :id", { id = javacast("int", arguments.webFormId) });
		ormExecuteQuery("DELETE FROM WebFormPost WHERE WebFormRef = :id", { id = javacast("int", arguments.webFormId) });
		entityDelete(found[1]);
	}
	return true;
}

// ********************************************************************************************************************
	// Submissions
// *********************************************************************************************************************

public struct function validateSubmission(required struct webForm hint="As returned by getForm().", required struct sent hint="The posted values, keyed by FieldName.", struct choiceCounts={} hint="From getChoiceCounts(); when given, a choice that has reached its limit is refused.") output="false" hint="Checks what a visitor sent against the form's fields. Returns { valid, errors: { fieldName: message }, values: { fieldName: cleaned value } }. Only the form's own fields are kept; anything else that was sent is ignored." {
	var result = { valid: true, errors: {}, values: [:] };
	var field = "";
	var value = "";
	var picked = [];
	var choice = "";
	var fullChoices = [];
	for (field in arguments.webForm.fields) {
		value = structKeyExists(arguments.sent, field.fieldName) ? arguments.sent[field.fieldName] : "";
		if (not isSimpleValue(value)) {
			value = "";
		}
		value = trim(value);
		switch (field.fieldType) {
			case "email":
				if (len(value) and not isValid("email", value)) {
					result.errors[field.fieldName] = application.blog.t("booking.error.email");
				}
			break;
			case "number":
				if (len(value) and not isNumeric(value)) {
					result.errors[field.fieldName] = application.blog.t("forms.error.number");
				}
			break;
			case "date":
				if (len(value) and not isDate(value)) {
					result.errors[field.fieldName] = application.blog.t("forms.error.date");
				}
			break;
			case "phone":
				if (len(value) and not reFind("^[0-9+().\-\s]{5,30}$", value)) {
					result.errors[field.fieldName] = application.blog.t("booking.error.phone");
				}
			break;
			case "select": case "radio":
				// Only one of the offered choices.
				if (len(value) and not arrayFind(field.choices, value)) {
					result.errors[field.fieldName] = application.blog.t("forms.error.option");
				}
			break;
			case "checkboxes":
				// Several choices, sent as a comma separated list; keep only the offered ones.
				picked = [];
				for (choice in listToArray(value)) {
					if (arrayFind(field.choices, trim(choice))) {
						arrayAppend(picked, trim(choice));
					}
				}
				value = arrayToList(picked, ", ");
			break;
			case "consent":
				// Stored as "yes" only when the box was checked.
				value = (len(value) and value neq "false" and value neq "0") ? "yes" : "";
			break;
		}
		if (field.required and not len(value) and not structKeyExists(result.errors, field.fieldName)) {
			result.errors[field.fieldName] = application.blog.t(field.fieldType eq "consent" ? "forms.error.checkBox" : "booking.required");
		}
		// Choice limits: refuse a picked choice that is already full.
		if (len(value) and not structKeyExists(result.errors, field.fieldName) and structKeyExists(field, "choiceLimits") and not structIsEmpty(field.choiceLimits)) {
			fullChoices = [];
			if (field.fieldType neq "checkboxes") {
				picked = [value];
			}
			for (choice in picked) {
				if (choiceSpotsLeft(field, choice, arguments.choiceCounts) eq 0) {
					arrayAppend(fullChoices, choice);
				}
			}
			if (arrayLen(fullChoices)) {
				result.errors[field.fieldName] = application.blog.t("forms.error.choiceFull", { count: arrayLen(fullChoices), choices: arrayToList(fullChoices, ", ") });
			}
		}
		result.values[field.fieldName] = left(value, 10000);
	}
	result.valid = structIsEmpty(result.errors);
	return result;
}

public numeric function saveSubmission(required struct webForm, required struct values, postId="0", struct rsvp={} hint="For an event RSVP (Events.cfc): { eventId, partySize, locationOptionId, amountTotal }. It is then saved as confirmed, with a token for its cancel link - or, when amountTotal is more than 0, held while the person pays (the payment webhook confirms it).", boolean tellAdmins="true" hint="False for a booking's questions: the booking is told itself (Bookings.cfc).") output="false" hint="Stores checked values (from validateSubmission) and returns the new submission's id. Email and Name are copied from the first email field and the first field labelled 'name'." {
	var submission = "";
	var field = "";
	var email = "";
	var name = "";
	for (field in arguments.webForm.fields) {
		if (not len(email) and field.fieldType eq "email" and structKeyExists(arguments.values, field.fieldName)) {
			email = arguments.values[field.fieldName];
		}
		if (not len(name) and listFindNoCase("text", field.fieldType) and findNoCase("name", field.label) and structKeyExists(arguments.values, field.fieldName)) {
			name = arguments.values[field.fieldName];
		}
	}
	transaction {
		submission = entityNew("WebFormSubmission");
		submission.setWebFormRef(arguments.webForm.webFormId);
		submission.setPostRef(isNumeric(arguments.postId) ? val(arguments.postId) : 0);
		submission.setEmail(left(email, 255));
		submission.setName(left(name, 255));
		submission.setValuesJson(serializeJSON(arguments.values));
		if (structKeyExists(arguments.rsvp, "eventId") and structKeyExists(arguments.rsvp, "amountTotal") and val(arguments.rsvp.amountTotal) gt 0) {
			submission.setStatus("held");
			submission.setPaymentStatus("pending");
			submission.setAmountTotal(javacast("bigdecimal", val(arguments.rsvp.amountTotal)));
			submission.setHoldExpiresAt(dateAdd("n", application.events.getHoldMinutes(), now()));
		} else if (structKeyExists(arguments.rsvp, "eventId")) {
			submission.setStatus("confirmed");
			submission.setPaymentStatus("none");
		} else {
			submission.setPaymentStatus("none");
		}
		if (structKeyExists(arguments.rsvp, "eventId")) {
			submission.setManageToken(lCase(hash(createUUID() & rand("SHA1PRNG") & getTickCount(), "SHA-256")));
			submission.setEventRef(javacast("int", arguments.rsvp.eventId));
			submission.setPartySize(javacast("int", arguments.rsvp.partySize));
			submission.setLocationOptionRef(javacast("int", arguments.rsvp.locationOptionId));
		} else {
			submission.setStatus("received");
			submission.setManageToken("");
			submission.setEventRef(javacast("int", 0));
			submission.setPartySize(javacast("int", 1));
			submission.setLocationOptionRef(javacast("int", 0));
		}
		submission.setCreated(now());
		submission.setDate(now());
		entitySave(submission);
	}
	// Admin notifications (2026-11-16, owner): a form sent, or an event sign-up (one held for payment is told when it's paid).
	if (arguments.tellAdmins and submission.getStatus() neq "held") {
		if (structKeyExists(arguments.rsvp, "eventId")) {
			tellAdminsSignup(arguments.rsvp.eventId, name, val(arguments.rsvp.partySize ?: 1));
		} else {
			try {
				application.blog.visitors.adminActivity({ "kind": "form", "name": left(name, 80), "what": left(arguments.webForm.title ?: "", 120) });
			} catch (any cfcatch) {}
		}
	}
	// An event sign-up confirmed at once (free) gives its event's member group now (step 7). A paid one waits for the payment.
	if (not structIsEmpty(arguments.rsvp) and structKeyExists(application, "events")) {
		application.events.syncMemberGroups(submission.getEmail() ?: "");
	}
	return submission.getWebFormSubmissionId();
}

public void function tellAdminsSignup(required numeric eventId, string name="", numeric partySize="1") output="false" hint="An event sign-up as an admin notification (blog.cfc adminActivity, 2026-11-16): who, how many, and the event's post title. Never stops the sign-up." {
	var post = "";
	try {
		post = queryExecute("SELECT p.Title FROM BlogEvent e JOIN Post p ON p.PostId = e.PostRef WHERE e.EventId = :id",
			{ id = { value = arguments.eventId, cfsqltype = "cf_sql_integer" } });
		application.blog.visitors.adminActivity({ "kind": "signup", "name": left(arguments.name, 80), "count": max(1, arguments.partySize),
			"postTitle": post.recordCount ? post.Title : "" });
	} catch (any cfcatch) {}
}

public array function getSubmissions(required numeric webFormId) output="false" hint="A form's submissions, newest first, with their values decoded." {
	var data = queryExecute("
		SELECT s.WebFormSubmissionId, s.PostRef, s.Email, s.Name, s.ValuesJson, s.Status, s.Created
		FROM WebFormSubmission s
		INNER JOIN WebForm f ON f.WebFormId = s.WebFormRef
		WHERE s.WebFormRef = :id AND f.BlogRef = :blogId
		ORDER BY s.Created DESC, s.WebFormSubmissionId DESC
	", { id = { value = arguments.webFormId, cfsqltype = "cf_sql_integer" }, blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } });
	var submissions = [];
	var values = {};
	cfloop(query="data") {
		values = {};
		if (len(data.ValuesJson) and isJSON(data.ValuesJson)) {
			values = deserializeJSON(data.ValuesJson);
		}
		arrayAppend(submissions, {
			webFormSubmissionId: data.WebFormSubmissionId,
			postId: data.PostRef,
			email: data.Email,
			name: data.Name,
			status: data.Status,
			created: data.Created,
			values: values
		});
	}
	return submissions;
}

public boolean function deleteSubmission(required numeric webFormSubmissionId) output="false" hint="Permanently deletes one submission of this blog's forms." {
	var found = queryExecute("
		SELECT s.WebFormSubmissionId FROM WebFormSubmission s INNER JOIN WebForm f ON f.WebFormId = s.WebFormRef
		WHERE s.WebFormSubmissionId = :id AND f.BlogRef = :blogId
	", { id = { value = arguments.webFormSubmissionId, cfsqltype = "cf_sql_integer" }, blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } });
	if (not found.recordCount) {
		return false;
	}
	transaction {
		ormExecuteQuery("DELETE FROM WebFormSubmission WHERE WebFormSubmissionId = :id", { id = javacast("int", arguments.webFormSubmissionId) });
	}
	return true;
}

public string function getSubmissionsCsv(required numeric webFormId) output="false" hint="A form's submissions as CSV: the date sent, then one column per field (current fields first, then any older field names still found in submissions)." {
	var webForm = getForm(webFormId = arguments.webFormId);
	var submissions = [];
	var columns = [];
	var labels = [];
	var seen = {};
	var field = "";
	var submission = "";
	var key = "";
	var row = [];
	var lines = [];
	if (structIsEmpty(webForm)) {
		return "";
	}
	submissions = getSubmissions(arguments.webFormId);
	for (field in webForm.fields) {
		arrayAppend(columns, field.fieldName);
		arrayAppend(labels, field.label);
		seen[field.fieldName] = true;
	}
	for (submission in submissions) {
		cfloop(collection=submission.values, item="key") {
			if (not structKeyExists(seen, key)) {
				arrayAppend(columns, key);
				arrayAppend(labels, key);
				seen[key] = true;
			}
		}
	}
	row = ["Sent"];
	for (key in labels) {arrayAppend(row, csvCell(key));}
	arrayAppend(lines, arrayToList(row, ","));
	for (submission in submissions) {
		row = [csvCell(dateTimeFormat(submission.created, "yyyy-mm-dd HH:nn"))];
		for (key in columns) {
			arrayAppend(row, csvCell(structKeyExists(submission.values, key) ? submission.values[key] : ""));
		}
		arrayAppend(lines, arrayToList(row, ","));
	}
	return arrayToList(lines, chr(13) & chr(10));
}

// ********************************************************************************************************************
	// The form on the site
// *********************************************************************************************************************

/* The owner's button and thank-you message (5.35): theirs on pages in the main language; one that was never changed from the
default, and any page in another language, has that language's words, which the owner rewords in Languages > Wording. */
public string function getButtonLabel(required struct webForm) output="false" {
	var saved = trim(arguments.webForm.buttonLabel);
	var isSignUp = listFindNoCase("Sign up,Sign me up", saved) gt 0;
	if (len(saved) and compare(saved, "Send") neq 0 and not len(application.blog.getPageLanguageCode()) and not (isSignUp and not application.blog.isEnglish())) {
		return saved;
	}
	return application.blog.t(isSignUp ? "events.signUp" : "forms.error.send");
}

public string function getConfirmation(required struct webForm) output="false" {
	var saved = trim(arguments.webForm.confirmationMessage);
	if (len(saved) and compare(saved, "Thank you. Your form was sent.") neq 0 and not len(application.blog.getPageLanguageCode())) {
		return saved;
	}
	return application.blog.t("forms.sent");
}

public string function renderFormHtml(required struct webForm hint="As returned by getForm().", boolean showCaptcha="false", struct choiceCounts={} hint="From getChoiceCounts(): limited choices then show how many spots are left, and a full one can't be picked.", string extraHtml="" hint="Already encoded HTML shown after the form's own fields, eg. an event RSVP's 'How many people?' (Events.cfc renderRsvpExtrasHtml).") output="false" hint="The HTML of a form for a post or page. Every label and value is encoded here. Kendo classes do the styling (k-textbox, k-checkbox, k-radio, k-button); assets/js/webForms.js turns the dropdowns and dates into Kendo widgets, fills in the captcha and sends the form." {
	var html = createObject("java", "java.lang.StringBuilder").init();
	// Not named "form": FORM is a ColdFusion scope.
	var webFormData = arguments.webForm;
	var idPrefix = "webForm" & webFormData.webFormId & "_";

	html.append('<form class="galaxieWebFormForm" data-alias="' & encodeForHtmlAttribute(webFormData.alias) & '" novalidate="novalidate">');
	if (len(webFormData.description)) {
		html.append('<p class="galaxieWebFormDescription">' & encodeLines(webFormData.description) & '</p>');
	}
	html.append(renderFieldsHtml(webFormData.fields, idPrefix, arguments.choiceCounts));
	html.append(arguments.extraHtml);

	// Spam protection: a field people never see. A bot that fills it in is told the form was sent, and nothing is kept.
	html.append('<div class="galaxieWebFormHp" aria-hidden="true"><label>' & encodeForHtml(application.blog.t("forms.error.leaveEmpty")) & ' <input type="text" name="website" tabindex="-1" autocomplete="off"></label></div>');

	if (arguments.showCaptcha) {
		// webForms.js asks the server for the image (the same captcha as the comment form).
		html.append('<div class="galaxieWebFormField galaxieWebFormCaptcha" data-field="captchaText"><label for="' & idPrefix & 'captchaText">' & encodeForHtml(application.blog.t("forms.error.captchaLabel")) & ' *</label><div class="galaxieWebFormCaptchaImage"></div><input type="text" class="k-textbox" id="' & idPrefix & 'captchaText" name="captchaText" autocomplete="off" required="required" aria-required="true" aria-describedby="' & idPrefix & 'captchaText_error"><div class="galaxieWebFormError k-widget k-tooltip k-tooltip-validation k-invalid-msg" id="' & idPrefix & 'captchaText_error" role="alert" hidden="hidden"></div></div>');
	}

	if (webFormData.offerSubscribe) {
		html.append('<div class="galaxieWebFormField galaxieWebFormChoice"><input type="checkbox" class="k-checkbox" id="' & idPrefix & 'subscribe" name="subscribeToBlog" value="yes"> <label for="' & idPrefix & 'subscribe">' & encodeForHtml(application.blog.t("forms.error.subscribe")) & '</label></div>');
	}

	html.append('<div class="galaxieWebFormActions"><button type="submit" class="k-button k-primary">' & encodeForHtml(getButtonLabel(webFormData)) & '</button></div>');
	html.append('<div class="galaxieWebFormStatus" role="status" aria-live="polite"></div>');
	html.append('</form>');
	return html.toString();
}

public string function renderFieldsHtml(required array fields hint="A form's fields, as getForm() returns them.", required string idPrefix hint="Makes the element ids unique on the page, eg. webForm7_.", struct choiceCounts={} hint="From getChoiceCounts().") output="false" hint="The HTML of a form's fields alone (2026-10-14): each field with its label, help and error message, encoded here. Used by renderFormHtml, and by the booking widget for a booking type's intake questions (Bookings)." {
	var html = createObject("java", "java.lang.StringBuilder").init();
	var field = "";
	var id = "";
	var choice = "";
	var choiceIndex = 0;
	var required = "";
	var describedBy = "";
	var spotsLeft = -1;
	for (field in arguments.fields) {
		id = idPrefix & field.fieldName;
		required = field.required ? ' required="required" aria-required="true"' : '';
		describedBy = ' aria-describedby="' & id & '_help ' & id & '_error"';
		html.append('<div class="galaxieWebFormField" data-field="' & encodeForHtmlAttribute(field.fieldName) & '" data-type="' & encodeForHtmlAttribute(field.fieldType) & '">');
		switch (field.fieldType) {
			case "radio": case "checkboxes":
				// A group: the label is a legend, and each choice has its own label.
				html.append('<fieldset class="galaxieWebFormGroup"' & describedBy & '><legend>' & encodeForHtml(field.label) & (field.required ? ' *' : '') & '</legend>');
				choiceIndex = 0;
				for (choice in field.choices) {
					choiceIndex = choiceIndex + 1;
					spotsLeft = choiceSpotsLeft(field, choice, arguments.choiceCounts);
					html.append('<div class="galaxieWebFormChoice"><input type="' & (field.fieldType eq "radio" ? "radio" : "checkbox") & '" class="' & (field.fieldType eq "radio" ? "k-radio" : "k-checkbox") & '" id="' & id & '_' & choiceIndex & '" name="' & encodeForHtmlAttribute(field.fieldName) & '" value="' & encodeForHtmlAttribute(choice) & '"' & (spotsLeft eq 0 ? ' disabled="disabled"' : '') & '> <label for="' & id & '_' & choiceIndex & '"' & (spotsLeft eq 0 ? ' class="k-state-disabled"' : '') & '>' & encodeForHtml(choice & choiceSpotsText(spotsLeft)) & '</label></div>');
				}
				html.append('</fieldset>');
			break;
			case "consent":
				html.append('<div class="galaxieWebFormChoice"><input type="checkbox" class="k-checkbox" id="' & id & '" name="' & encodeForHtmlAttribute(field.fieldName) & '" value="yes"' & required & describedBy & '> <label for="' & id & '">' & encodeForHtml(len(field.options) ? field.options : field.label) & (field.required ? ' *' : '') & '</label></div>');
			break;
			default:
				html.append('<label for="' & id & '">' & encodeForHtml(field.label) & (field.required ? ' *' : '') & '</label>');
				switch (field.fieldType) {
					case "textarea":
						html.append('<textarea class="k-textbox" id="' & id & '" name="' & encodeForHtmlAttribute(field.fieldName) & '" rows="5" maxlength="10000" placeholder="' & encodeForHtmlAttribute(field.placeholder) & '"' & required & describedBy & '></textarea>');
					break;
					case "select":
						// webForms.js makes this a Kendo DropDownList.
						html.append('<select id="' & id & '" name="' & encodeForHtmlAttribute(field.fieldName) & '"' & required & describedBy & '><option value="">' & encodeForHtml(application.blog.t("forms.error.select")) & '</option>');
						for (choice in field.choices) {
							spotsLeft = choiceSpotsLeft(field, choice, arguments.choiceCounts);
							html.append('<option value="' & encodeForHtmlAttribute(choice) & '"' & (spotsLeft eq 0 ? ' disabled="disabled"' : '') & '>' & encodeForHtml(choice & choiceSpotsText(spotsLeft)) & '</option>');
						}
						html.append('</select>');
					break;
					case "date":
						// webForms.js makes this a Kendo DatePicker.
						html.append('<input type="text" class="galaxieWebFormDate" id="' & id & '" name="' & encodeForHtmlAttribute(field.fieldName) & '"' & required & describedBy & '>');
					break;
					default:
						// A signed-in member's details are filled into empty fields like these (2026-10-15) - see assets/js/members.js.
						memberFill = field.fieldType eq "email" ? "email" : (field.fieldType eq "phone" ? "phone" : (field.fieldType eq "text" and reFindNoCase("^(your |full )?name$", trim(field.label)) ? "name" : ""));
						html.append('<input type="' & (field.fieldType eq "email" ? "email" : (field.fieldType eq "phone" ? "tel" : (field.fieldType eq "number" ? "number" : "text"))) & '" class="k-textbox" id="' & id & '" name="' & encodeForHtmlAttribute(field.fieldName) & '" maxlength="1000" placeholder="' & encodeForHtmlAttribute(field.placeholder) & '"' & (field.fieldType eq "email" ? ' autocomplete="email"' : '') & (len(memberFill) ? ' data-member-fill="' & memberFill & '"' : '') & required & describedBy & '>');
				}
		}
		if (len(field.helpText)) {
			html.append('<div class="galaxieWebFormHelp" id="' & id & '_help">' & encodeForHtml(field.helpText) & '</div>');
		}
		// Filled in by webForms.js when the server says this field needs a look. Kendo's own validation message classes.
		html.append('<div class="galaxieWebFormError k-widget k-tooltip k-tooltip-validation k-invalid-msg" id="' & id & '_error" role="alert" hidden="hidden"></div>');
		html.append('</div>');
	}
	return html.toString();
}

// ********************************************************************************************************************
	// Helpers
// *********************************************************************************************************************

// ********************************************************************************************************************
	// On the site (2026-10-13): the posts a form is assigned to ("Show on"), and its public sign-up list
// *********************************************************************************************************************

private array function existingPostIds(required array postIds) output="false" hint="The ids given that are this blog's posts or pages and aren't deleted, in the order given, without repeats." {
	var wanted = [];
	var found = {};
	var kept = [];
	var postId = "";
	var rows = "";
	for (postId in arguments.postIds) {
		if (isSimpleValue(postId) and isNumeric(postId) and postId gt 0 and not arrayFind(wanted, int(postId))) {
			arrayAppend(wanted, int(postId));
		}
	}
	if (not arrayLen(wanted)) {
		return kept;
	}
	rows = queryExecute("SELECT PostId FROM Post WHERE PostId IN (:ids) AND BlogRef = :blogId AND (Remove IS NULL OR Remove = #application.sqlFalse#)", {
		ids = { value = arrayToList(wanted), cfsqltype = "cf_sql_integer", list = true },
		blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } });
	cfloop(query="rows") {
		found[rows.PostId] = true;
	}
	for (postId in wanted) {
		if (structKeyExists(found, postId)) {
			arrayAppend(kept, postId);
		}
	}
	return kept;
}

public array function getPostChoices() output="false" hint="Every post and page of this blog that isn't deleted, by title, for the form editor's 'Show on' list: [{ postId, title, released }]." {
	var posts = [];
	var rows = queryExecute("
		SELECT PostId, Title, Released FROM Post
		WHERE BlogRef = :blogId AND (Remove IS NULL OR Remove = #application.sqlFalse#)
		ORDER BY Title
	", { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } });
	cfloop(query="rows") {
		arrayAppend(posts, { "postId": rows.PostId, "title": rows.Title, "released": isTrue(rows.Released) });
	}
	return posts;
}

public array function getShowOnPosts(required numeric webFormId) output="false" hint="The posts and pages a form is assigned to, as [{ postId, title, released }]." {
	var posts = [];
	var rows = queryExecute("
		SELECT p.PostId, p.Title, p.Released
		FROM WebFormPost wp INNER JOIN Post p ON p.PostId = wp.PostRef
		WHERE wp.WebFormRef = :id AND p.BlogRef = :blogId AND (p.Remove IS NULL OR p.Remove = #application.sqlFalse#)
		ORDER BY wp.WebFormPostId
	", { id = { value = arguments.webFormId, cfsqltype = "cf_sql_integer" }, blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } });
	cfloop(query="rows") {
		arrayAppend(posts, { "postId": rows.PostId, "title": rows.Title, "released": isTrue(rows.Released) });
	}
	return posts;
}

public array function getPlacementsForPost(required numeric postId) output="false" hint="The active forms assigned to a post, and what each shows there: [{ alias, title, showForm, showList }]. Used below the post's text (includes/templates/blogContentHtml.cfm) and by the post editor's note." {
	var placements = [];
	var mode = "";
	var rows = queryExecute("
		SELECT f.Alias, f.Title, f.ShowOnMode, f.PublicList
		FROM WebFormPost wp INNER JOIN WebForm f ON f.WebFormId = wp.WebFormRef
		WHERE wp.PostRef = :postId AND f.BlogRef = :blogId AND f.Active = #application.sqlTrue#
		ORDER BY wp.WebFormPostId
	", { postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" }, blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } });
	cfloop(query="rows") {
		// As in getForm: a list needs the privacy switch.
		mode = isTrue(rows.PublicList) and listFind("formAndList,list", rows.ShowOnMode) ? rows.ShowOnMode : "form";
		arrayAppend(placements, { alias: rows.Alias, title: rows.Title, showForm: mode neq "list", showList: mode neq "form" });
	}
	return placements;
}

public boolean function setSubmissionHidden(required numeric webFormSubmissionId, required boolean hidden) output="false" hint="Hides a submission from the form's public sign-up list, or shows it again. A hidden submission still holds its spot under the choice limits; only deleting it frees the spot." {
	var found = queryExecute("
		SELECT s.WebFormSubmissionId FROM WebFormSubmission s INNER JOIN WebForm f ON f.WebFormId = s.WebFormRef
		WHERE s.WebFormSubmissionId = :id AND f.BlogRef = :blogId
	", { id = { value = arguments.webFormSubmissionId, cfsqltype = "cf_sql_integer" }, blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } });
	if (not found.recordCount) {
		return false;
	}
	transaction {
		ormExecuteQuery("UPDATE WebFormSubmission SET Status = :status WHERE WebFormSubmissionId = :id", { status = (arguments.hidden ? "hidden" : "received"), id = javacast("int", arguments.webFormSubmissionId) });
	}
	return true;
}

public struct function getMemberValues(required struct webForm, required struct member hint="From Members.getCurrentMember().") output="false" hint="A form that needs a sign-in (SendAccess members, 2026-11-19): { prefill: { fieldName: value }, locked: [ fieldName ] } for the signed-in member. The first email field is their account's address and can't be changed; a Name field starts with their name." {
	var result = { "prefill": {}, "locked": [] };
	var field = "";
	var emailDone = false;
	for (field in arguments.webForm.fields) {
		if (field.fieldType eq "email" and not emailDone and len(arguments.member.email ?: "")) {
			result.prefill[field.fieldName] = arguments.member.email;
			arrayAppend(result.locked, field.fieldName);
			emailDone = true;
		} else if (field.fieldType eq "text" and listFindNoCase("name,full name,your name", trim(field.label)) and len(arguments.member.name ?: "")) {
			result.prefill[field.fieldName] = arguments.member.name;
		}
	}
	return result;
}

public any function getMemberSentDate(required struct webForm, required string email) output="false" hint="When this email address last sent the form (not counting cancelled ones), or an empty string. Used to let a member send a form with a public list only once." {
	var rows = "";
	if (not len(trim(arguments.email))) {
		return "";
	}
	rows = queryExecute("
		SELECT MAX(Created) AS LastSent FROM WebFormSubmission
		WHERE WebFormRef = :id AND LOWER(Email) = :email AND (Status IS NULL OR Status <> 'cancelled')
	", { id = { value = arguments.webForm.webFormId, cfsqltype = "cf_sql_integer" }, email = { value = lCase(trim(arguments.email)), cfsqltype = "cf_sql_varchar" } });
	return rows.recordCount and isDate(rows.LastSent) ? rows.LastSent : "";
}

public string function renderPublicListHtml(required struct webForm hint="As returned by getForm().") output="false" hint="The form's public sign-up list: a summary of the limited choices, a search box and a table of the fields marked 'Show in the public list', oldest sign-up first. Hidden submissions are left out. Empty when the form's privacy switch (PublicList) is off. Every value is encoded here; assets/js/webForms.js adds the searching and sorting." {
	var html = createObject("java", "java.lang.StringBuilder").init();
	var columns = [];
	var field = "";
	var choice = "";
	var counts = "";
	var summary = [];
	var parts = [];
	var rows = "";
	var values = "";
	var value = "";
	var shown = 0;
	var optInField = "";
	var listed = 0;
	if (not arguments.webForm.publicList) {
		return "";
	}
	// "List me" (2026-11-19, owner, for the Petition form): an optional consent box marked "Show in the public sign-up list"
	// isn't a column. It decides who is listed: only the people who checked it get a row, and everyone is still counted. A
	// required consent box is checked by everyone, so it stays an ordinary Yes column.
	for (field in arguments.webForm.fields) {
		if (field.showPublic and field.fieldType eq "consent" and not field.required and not isStruct(optInField)) {
			optInField = field;
		} else if (field.showPublic) {
			arrayAppend(columns, field);
		}
	}

	// The summary: each limited choice as taken/limit, so people see what is still needed before they sign up.
	counts = getChoiceCounts(arguments.webForm);
	for (field in arguments.webForm.fields) {
		if (structKeyExists(counts, field.fieldName)) {
			parts = [];
			for (choice in field.choices) {
				if (structKeyExists(field.choiceLimits, choice)) {
					arrayAppend(parts, encodeForHtml(choice) & " " & counts[field.fieldName][choice] & "/" & field.choiceLimits[choice] & (counts[field.fieldName][choice] gte field.choiceLimits[choice] ? " " & application.blog.t("forms.error.full") : ""));
				}
			}
			arrayAppend(summary, '<p class="galaxieWebFormListSummary"><b>' & encodeForHtml(field.label) & '</b> ' & arrayToList(parts, " &middot; ") & '</p>');
		}
	}
	html.append(arrayToList(summary, ""));

	rows = queryExecute("
		SELECT ValuesJson FROM WebFormSubmission
		WHERE WebFormRef = :id AND (Status IS NULL OR Status NOT IN ('hidden', 'cancelled'))
		ORDER BY Created, WebFormSubmissionId
	", { id = { value = arguments.webForm.webFormId, cfsqltype = "cf_sql_integer" } });

	if (not arrayLen(columns)) {
		return html.toString();
	}
	if (not rows.recordCount) {
		html.append('<p class="galaxieWebFormListEmpty">' & encodeForHtml(application.blog.t(isStruct(optInField) ? "forms.error.noneSigned" : "forms.error.noneSignedUp")) & '</p>');
		return html.toString();
	}

	if (isStruct(optInField)) {
		// Keep only the people who asked to be listed; the count says how many signed in all.
		cfloop(query="rows") {
			try {
				values = deserializeJSON(rows.ValuesJson);
			} catch (any cfcatch) {values = {};}
			if (isStruct(values) and structKeyExists(values, optInField.fieldName) and isSimpleValue(values[optInField.fieldName]) and len(values[optInField.fieldName])) {
				listed = listed + 1;
			}
		}
		html.append('<p class="galaxieWebFormListSummary"><b>' & encodeForHtml(application.blog.t(arguments.webForm.sendAccess eq "members" ? "forms.error.signedCountAccount" : "forms.error.signedCount", { count: rows.recordCount })) & '</b>' & (listed ? ' ' & encodeForHtml(application.blog.t("forms.error.askedListed", { number: listed })) : '') & '</p>');
		if (not listed) {
			return html.toString();
		}
	}

	if (arguments.webForm.sendAccess eq "members" and not isStruct(optInField)) {
		html.append('<p class="galaxieWebFormListSummary">' & encodeForHtml(application.blog.t("forms.error.everyoneAccount")) & '</p>');
	}
	html.append('<div class="galaxieWebFormListTools"><input type="search" class="k-textbox galaxieWebFormListSearch" placeholder="' & encodeForHtmlAttribute(application.blog.t("forms.error.search")) & '" aria-label="' & encodeForHtmlAttribute(application.blog.t("forms.error.searchLabel")) & '"> <span class="galaxieWebFormListCount" aria-live="polite">' & encodeForHtml(isStruct(optInField) ? application.blog.t("forms.error.listed", { number: listed }) : application.blog.t("forms.error.signUps", { count: rows.recordCount })) & '</span></div>');
	html.append('<table class="galaxieWebFormListTable k-content"><thead><tr>');
	for (field in columns) {
		// A button in each heading sorts by that column (webForms.js).
		html.append('<th class="k-header" scope="col"><button type="button" class="galaxieWebFormListSort">' & encodeForHtml(field.label) & '</button></th>');
	}
	html.append('</tr></thead><tbody>');
	cfloop(query="rows") {
		values = {};
		try {
			values = deserializeJSON(rows.ValuesJson);
		} catch (any cfcatch) {values = {};}
		if (isStruct(values) and isStruct(optInField) and not (structKeyExists(values, optInField.fieldName) and isSimpleValue(values[optInField.fieldName]) and len(values[optInField.fieldName]))) {
			// Didn't ask to be listed.
		} else if (isStruct(values)) {
			html.append('<tr>');
			for (field in columns) {
				value = structKeyExists(values, field.fieldName) and isSimpleValue(values[field.fieldName]) ? values[field.fieldName] : "";
				if (field.fieldType eq "consent") {
					value = len(value) ? application.blog.t("forms.error.yes") : "";
				}
				// data-label: the column name, shown beside the value when the rows stack on a phone.
				html.append('<td data-label="' & encodeForHtmlAttribute(field.label) & '">' & encodeLines(value) & '</td>');
			}
			html.append('</tr>');
		}
	}
	html.append('</tbody></table>');
	return html.toString();
}

private string function onSite(required string key, required string title hint="Already HTML encoded.", string language = "") output="false" hint="The text of a link that stands in for a form, booking, product, scene or documents in an email or a feed (5.35), in the language. The words are encoded; the title, already encoded, is put in after." {
	return replace(encodeForHtml(application.blog.t(arguments.key, { name: "{name}" }, arguments.language)), encodeForHtml("{name}"), arguments.title, "all");
}

public string function addPlacementLinks(required string html, required numeric postId, required string linkUrl, string language = "" hint="The words' language (5.35); empty is the page's.") output="false" hint="Adds links for the forms assigned to a post under 'Show on' (they aren't in the post's text, so replacePlaceholders doesn't see them) to the end of the HTML, for the subscriber email and the feeds." {
	var result = arguments.html;
	var placement = "";
	for (placement in getPlacementsForPost(arguments.postId)) {
		if (placement.showForm) {
			result = result & '<p><a href="' & encodeForHtmlAttribute(arguments.linkUrl) & '">' & encodeForHtml(application.blog.t("email.formOnSite", { name: placement.title }, arguments.language)) & '</a></p>';
		} else {
			result = result & '<p><a href="' & encodeForHtmlAttribute(arguments.linkUrl) & '">' & encodeForHtml(application.blog.t("email.formListOnSite", { name: placement.title }, arguments.language)) & '</a></p>';
		}
	}
	return result;
}

public string function replacePlaceholders(required string html, required string linkUrl hint="The post's own address.", string language = "" hint="The links' language (5.35); empty is the page's.") output="false" hint="Swaps each form placed in a post (<div class='galaxieWebForm' data-webform='alias'>[Form: Title]</div>) for a link to the post, for where the form can't work: the subscriber email (Renderer.cfc) and the RSS and Atom feeds (blog.cfc, which then reduce it to its text). Returns the HTML unchanged when it has no forms." {
	var result = arguments.html;
	var match = "";
	var title = "";
	var replacement = "";
	var position = 1;
	if (not findNoCase("galaxieWebForm", result) and not findNoCase("galaxieBooking", result) and not findNoCase("galaxieProduct", result) and not findNoCase("galaxieScene", result) and not findNoCase("galaxieDocuments", result)) {
		return result;
	}
	while (true) {
		// Our own markup, written by the Insert Form window; the class may sit anywhere among the attributes.
		// Both kinds: the form (galaxieWebForm) and its sign-up list (galaxieWebFormList).
		// And a scene placed in the text (Insert, Scene; 11-07): it can't play in a feed or an email either.
		match = reFindNoCase('<div[^>]*class="[^"]*\bgalaxie(WebForm|WebFormList|Booking|Product|Scene|Documents)\b[^"]*"[^>]*>(.*?)</div>', result, position, true);
		if (not match.pos[1]) {
			break;
		}
		// The text inside reads "[Form: Title]" or "[Sign-up list: Title]", already HTML encoded. The quotes around it below are
		// plain ones, not &quot;: the feeds strip the tags but not the entities, so &quot; would reach feed readers as text.
		title = trim(reReplace(mid(result, match.pos[3], match.len[3]), "<[^>]*>", "", "all"));
		title = trim(reReplaceNoCase(title, "^\[(Form|Sign-up list|Booking|Product|Scene):\s*(.*)\]$", "\2"));
		if (mid(result, match.pos[2], match.len[2]) eq "Scene") {
			replacement = '<p><a href="' & encodeForHtmlAttribute(arguments.linkUrl) & '">' & onSite(len(title) ? "email.sceneOnSite" : "email.sceneOnSiteAny", title, arguments.language) & '</a></p>';
		} else if (mid(result, match.pos[2], match.len[2]) eq "Booking") {
			// A booking widget (Bookings, 2026-10-14).
			replacement = '<p><a href="' & encodeForHtmlAttribute(arguments.linkUrl) & '">' & onSite(len(title) and title neq "All bookings" ? "email.bookingOnSite" : "email.bookingOnSiteAny", title, arguments.language) & '</a></p>';
		} else if (mid(result, match.pos[2], match.len[2]) eq "Documents") {
			// The Documents block (2026-12-17): never what is in it, since a feed or an email goes to everyone.
			replacement = '<p><a href="' & encodeForHtmlAttribute(arguments.linkUrl) & '">' & onSite("email.documentsOnSite", "", arguments.language) & '</a></p>';
		} else if (mid(result, match.pos[2], match.len[2]) eq "Product") {
			// A product card (the shop, 2026-10-21).
			replacement = '<p><a href="' & encodeForHtmlAttribute(arguments.linkUrl) & '">' & onSite(len(title) and title neq "All products" ? "email.productOnSite" : "email.productOnSiteAny", title, arguments.language) & '</a></p>';
		} else if (mid(result, match.pos[2], match.len[2]) eq "WebFormList") {
			replacement = '<p><a href="' & encodeForHtmlAttribute(arguments.linkUrl) & '">' & onSite(len(title) ? "email.formListOnSite" : "email.formListOnSiteAny", title, arguments.language) & '</a></p>';
		} else {
			replacement = '<p><a href="' & encodeForHtmlAttribute(arguments.linkUrl) & '">' & onSite(len(title) ? "email.formOnSite" : "email.formOnSiteAny", title, arguments.language) & '</a></p>';
		}
		// left() with 0 throws on ACF (Lucee allows it), so a placeholder at the very start of the post needs its own case.
		result = (match.pos[1] gt 1 ? left(result, match.pos[1] - 1) : "") & replacement & mid(result, match.pos[1] + match.len[1], len(result));
		position = match.pos[1] + len(replacement);
	}
	return result;
}

// Choice limits (2026-10-13): a select, radio or checkboxes field can cap how many submissions pick each choice, eg. at most 4
// desserts for a potluck. The limits are stored as JSON in WebFormField.ChoiceLimits. The counts come from the submissions that
// are kept, so deleting a submission frees its spot. ProxyController's submitWebForm counts and saves inside one lock per form,
// so two people can't both take the last spot.

private struct function parseChoiceLimits(required string choiceLimitsJson, required string fieldType, required array choices) output="false" hint="The stored limits as { choice: number }, keeping only the field's current choices and whole numbers of at least 1." {
	var stored = {};
	var limits = {};
	var choice = "";
	if (not listFindNoCase(variables.choiceTypes, arguments.fieldType) or not len(trim(arguments.choiceLimitsJson))) {
		return limits;
	}
	try {
		stored = deserializeJSON(arguments.choiceLimitsJson);
	} catch (any cfcatch) {return limits;}
	if (not isStruct(stored)) {
		return limits;
	}
	for (choice in arguments.choices) {
		if (structKeyExists(stored, choice) and isNumeric(stored[choice]) and int(stored[choice]) gte 1) {
			limits[choice] = int(stored[choice]);
		}
	}
	return limits;
}

private string function serializeChoiceLimits(required any choiceLimits hint="A struct of { choice: number }; anything else counts as no limits.", required string fieldType, required array choices) output="false" hint="The limits the editor sent, as the JSON stored in WebFormField.ChoiceLimits, or an empty string when there are none." {
	var limits = [:];
	var choice = "";
	if (not isStruct(arguments.choiceLimits) or not listFindNoCase(variables.choiceTypes, arguments.fieldType)) {
		return "";
	}
	for (choice in arguments.choices) {
		if (structKeyExists(arguments.choiceLimits, choice) and isNumeric(arguments.choiceLimits[choice]) and int(arguments.choiceLimits[choice]) gte 1) {
			limits[choice] = min(int(arguments.choiceLimits[choice]), 100000);
		}
	}
	return structIsEmpty(limits) ? "" : left(serializeJSON(limits), 2000);
}

public struct function getChoiceCounts(required struct webForm hint="As returned by getForm().") output="false" hint="How many kept submissions picked each limited choice: { fieldName: { choice: count } }. Only fields with limits are counted, and a form without any limits returns an empty struct without reading the submissions." {
	var counts = {};
	var field = "";
	var choice = "";
	var rows = "";
	var values = "";
	var value = "";
	for (field in arguments.webForm.fields) {
		if (structKeyExists(field, "choiceLimits") and not structIsEmpty(field.choiceLimits)) {
			counts[field.fieldName] = {};
			cfloop(collection=field.choiceLimits, item="choice") {
				counts[field.fieldName][choice] = 0;
			}
		}
	}
	if (structIsEmpty(counts)) {
		return counts;
	}
	rows = queryExecute("SELECT ValuesJson FROM WebFormSubmission WHERE WebFormRef = :id AND (Status IS NULL OR Status <> 'cancelled')",
		{ id = { value = arguments.webForm.webFormId, cfsqltype = "cf_sql_integer" } });
	cfloop(query="rows") {
		try {
			values = deserializeJSON(rows.ValuesJson);
		} catch (any cfcatch) {values = {};}
		if (isStruct(values)) {
			for (field in arguments.webForm.fields) {
				if (structKeyExists(counts, field.fieldName) and structKeyExists(values, field.fieldName) and isSimpleValue(values[field.fieldName])) {
					// A checkbox group is stored as "a, b"; padding both sides finds a whole choice even when it has a comma in it.
					value = ", " & values[field.fieldName] & ", ";
					cfloop(collection=counts[field.fieldName], item="choice") {
						if ((field.fieldType eq "checkboxes" and find(", " & choice & ", ", value)) or (field.fieldType neq "checkboxes" and values[field.fieldName] eq choice)) {
							counts[field.fieldName][choice] = counts[field.fieldName][choice] + 1;
						}
					}
				}
			}
		}
	}
	return counts;
}

public numeric function choiceSpotsLeft(required struct field, required string choice, required struct choiceCounts hint="From getChoiceCounts().") output="false" hint="How many more submissions can pick this choice, or -1 when it has no limit." {
	var taken = 0;
	if (not structKeyExists(arguments.field, "choiceLimits") or not structKeyExists(arguments.field.choiceLimits, arguments.choice)) {
		return -1;
	}
	if (structKeyExists(arguments.choiceCounts, arguments.field.fieldName) and structKeyExists(arguments.choiceCounts[arguments.field.fieldName], arguments.choice)) {
		taken = arguments.choiceCounts[arguments.field.fieldName][arguments.choice];
	}
	return max(arguments.field.choiceLimits[arguments.choice] - taken, 0);
}

private string function choiceSpotsText(required numeric spotsLeft) output="false" hint="What a visitor sees after a limited choice, eg. ' (3 spots left)' or ' (full)'; empty for a choice without a limit." {
	if (arguments.spotsLeft lt 0) {
		return "";
	} else if (arguments.spotsLeft eq 0) {
		return " " & application.blog.t("forms.error.full");
	}
	return " " & application.blog.t("forms.error.spots", { count: arguments.spotsLeft });
}

private string function encodeLines(required string text) output="false" hint="Encodes text for HTML and keeps its line breaks as <br/>. Adobe ColdFusion's encodeForHtml turns a newline into &##xa;, Lucee's leaves it as it is (2026-10-14), so both are handled." {
	return replace(replaceNoCase(encodeForHtml(replace(arguments.text, chr(13), "", "all")), "&##xa;", chr(10), "all"), chr(10), "<br/>", "all");
}

public string function makeFieldName(required string label, struct usedNames={} hint="Names already used in this form (lower case keys).") output="false" hint="A short key for a field, made from its label (eg. 'Your email address' -> 'yourEmailAddress'), unique within the form." {
	var words = listToArray(reReplace(lCase(arguments.label), "[^a-z0-9]+", " ", "all"), " ");
	var name = "";
	var i = 0;
	var candidate = "";
	for (i = 1; i <= min(arrayLen(words), 5); i++) {
		name = name & (i eq 1 ? words[i] : uCase(left(words[i], 1)) & mid(words[i], 2, len(words[i])));
	}
	if (not len(name) or reFind("^[0-9]", name)) {
		name = "field" & name;
	}
	name = left(name, 60);
	candidate = name;
	i = 1;
	while (structKeyExists(arguments.usedNames, lCase(candidate))) {
		i = i + 1;
		candidate = name & i;
	}
	return candidate;
}

private string function makeUniqueAlias(required string title) output="false" hint="A url-style alias from the title (eg. 'Contact Us' -> 'contact-us'), unique among this blog's forms." {
	var base = left(reReplace(reReplace(lCase(trim(arguments.title)), "[^a-z0-9]+", "-", "all"), "^-+|-+$", "", "all"), 90);
	var candidate = "";
	var i = 1;
	if (not len(base)) {
		base = "form";
	}
	candidate = base;
	// The lookup is in its own function: Adobe ColdFusion can't evaluate a struct literal inside a cfloop condition.
	while (aliasIsTaken(candidate)) {
		i = i + 1;
		candidate = base & "-" & i;
	}
	return candidate;
}

private boolean function aliasIsTaken(required string alias) output="false" {
	return arrayLen(ormExecuteQuery("FROM WebForm WHERE Alias = :alias AND BlogRef = :blogId", { alias = arguments.alias, blogId = javacast("int", application.BlogDbObj.getBlogId()) })) gt 0;
}

private string function csvCell(required value) output="false" hint="One CSV cell, quoted, with quotes doubled. A value that starts with = + - or @ gets a leading apostrophe so a spreadsheet doesn't run it as a formula." {
	var text = isSimpleValue(arguments.value) ? toString(arguments.value) : "";
	if (reFind("^[=+\-@]", text)) {
		text = "'" & text;
	}
	return '"' & replace(text, '"', '""', "all") & '"';
}

private string function valueOrEmpty(value) output="false" hint="A string column's value, or an empty string when it is NULL." {
	if (isNull(arguments.value)) {
		return "";
	}
	return arguments.value;
}

private boolean function isTrue(value, boolean defaultValue="false") output="false" hint="A boolean column or form value however it arrives (true/false, 1/0, yes/no, on); NULL or empty uses the default." {
	if (isNull(arguments.value) or not isSimpleValue(arguments.value) or not len(arguments.value)) {
		return arguments.defaultValue;
	}
	if (arguments.value eq "on") {
		return true;
	}
	if (isBoolean(arguments.value)) {
		return arguments.value;
	}
	return arguments.defaultValue;
}

}
