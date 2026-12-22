component displayName="Locations" output="false" hint="Where bookings (and later events) happen: in person, online or by phone (2026-10-14). The blog owner sets these up once under Bookings > Locations, and a booking type offers one or more of them; when it offers several, the visitor picks one. Created once as application.locations in Application.cfc. The entity is LocationOption (models/entities). See doc/aiDraftArticles/eventsAndFormsDesign.cfm, 'A shared Location'." {

	/*
		Every write is inside a cftransaction: the application sets ormsettings.flushAtRequestEnd = false, so an entity change made
		outside a transaction (without ormFlush) would never reach the database.
		2026-11-21: converted from tags to script (no change in what it does).
	*/

	public any function init() output="false" {
		// The kinds, in the order the editor offers them.
		variables.kinds = [
			{ kind: "inPerson", label: "In person" },
			{ kind: "online", label: "Online (video call)" },
			{ kind: "phone", label: "Phone" }
		];
		variables.kindList = "inPerson,online,phone";
		return this;
	}

	public array function getKinds() output="false" {
		return duplicate(variables.kinds);
	}

	/* ********************************************************************************************************************
		Reading
	********************************************************************************************************************* */

	public array function getLocations(boolean activeOnly=false) output="false"
			hint="This blog's locations in their sort order, each as getLocation() returns it." {
		var locations = [];
		var entity = "";
		var found = ormExecuteQuery("FROM LocationOption WHERE BlogRef = :blogId ORDER BY SortOrder, LocationOptionId", { blogId = javacast("int", application.BlogDbObj.getBlogId()) });
		for (entity in found) {
			if (not arguments.activeOnly or isTrue(entity.getActive(), true)) {
				arrayAppend(locations, toStruct(entity));
			}
		}
		return locations;
	}

	public struct function getLocation(required locationOptionId) output="false"
			hint="One location of this blog, or an empty struct when there is no such location." {
		var found = [];
		if (isNumeric(arguments.locationOptionId) and arguments.locationOptionId gt 0) {
			found = ormExecuteQuery("FROM LocationOption WHERE LocationOptionId = :id AND BlogRef = :blogId", { id = javacast("int", arguments.locationOptionId), blogId = javacast("int", application.BlogDbObj.getBlogId()) });
		}
		return arrayLen(found) ? toStruct(found[1]) : {};
	}

	private struct function toStruct(required entity) output="false" {
		var location = {
			locationOptionId: arguments.entity.getLocationOptionId(),
			kind: valueOrEmpty(arguments.entity.getKind()),
			label: valueOrEmpty(arguments.entity.getLabel()),
			venueName: valueOrEmpty(arguments.entity.getVenueName()),
			address: valueOrEmpty(arguments.entity.getAddress()),
			onlineLinkMode: valueOrEmpty(arguments.entity.getOnlineLinkMode()),
			onlineUrl: valueOrEmpty(arguments.entity.getOnlineUrl()),
			phoneDirection: valueOrEmpty(arguments.entity.getPhoneDirection()),
			phoneNumber: valueOrEmpty(arguments.entity.getPhoneNumber()),
			instructions: valueOrEmpty(arguments.entity.getInstructions()),
			active: isTrue(arguments.entity.getActive(), true),
			sortOrder: val(valueOrEmpty(arguments.entity.getSortOrder()))
		};
		if (not listFind(variables.kindList, location.kind)) { location.kind = "inPerson"; }
		if (location.onlineLinkMode neq "later") { location.onlineLinkMode = "fixed"; }
		if (location.phoneDirection neq "youCall") { location.phoneDirection = "weCall"; }
		return location;
	}

	/* ********************************************************************************************************************
		Saving (admin)
	********************************************************************************************************************* */

	public struct function saveLocation(
		required struct data hint="locationOptionId (0 = new), kind, label, venueName, address, onlineLinkMode, onlineUrl, phoneDirection, phoneNumber, instructions, active, sortOrder."
	) output="false" hint="Creates or updates a location. Returns { success, locationOptionId, errors[] }; nothing is saved when something is wrong." {
		var result = { success: false, locationOptionId: 0, errors: [] };
		var d = arguments.data;
		var kind = structKeyExists(d, "kind") and listFind(variables.kindList, d.kind) ? d.kind : "";
		var label = left(trim(structKeyExists(d, "label") ? d.label : ""), 125);
		var address = left(trim(replace(structKeyExists(d, "address") ? d.address : "", chr(13), "", "all")), 1000);
		var onlineLinkMode = structKeyExists(d, "onlineLinkMode") and d.onlineLinkMode eq "later" ? "later" : "fixed";
		var onlineUrl = left(trim(structKeyExists(d, "onlineUrl") ? d.onlineUrl : ""), 1000);
		var phoneDirection = structKeyExists(d, "phoneDirection") and d.phoneDirection eq "youCall" ? "youCall" : "weCall";
		var phoneNumber = left(trim(structKeyExists(d, "phoneNumber") ? d.phoneNumber : ""), 50);
		var isNew = not (structKeyExists(d, "locationOptionId") and isNumeric(d.locationOptionId) and d.locationOptionId gt 0);
		var entity = "";
		var existing = [];

		// Check everything first.
		if (not len(kind)) {
			arrayAppend(result.errors, "Choose how people meet: in person, online or phone.");
		}
		if (not len(label)) {
			arrayAppend(result.errors, "The location needs a name that visitors choose from, eg. ""In person (Seattle office)"".");
		}
		if (kind eq "inPerson" and not len(address)) {
			arrayAppend(result.errors, "An in-person location needs an address.");
		}
		if (kind eq "online" and onlineLinkMode eq "fixed") {
			if (not len(onlineUrl)) {
				arrayAppend(result.errors, "Enter the meeting link, or choose to email the link before each meeting.");
			} else if (not reFindNoCase("^https?://[^\s]+$", onlineUrl)) {
				arrayAppend(result.errors, "The meeting link must start with http:// or https://.");
			}
		}
		if (kind eq "phone" and phoneDirection eq "youCall") {
			if (not len(phoneNumber)) {
				arrayAppend(result.errors, "Enter the number visitors should call.");
			} else if (not reFind("^[0-9+().\-\s]{5,50}$", phoneNumber)) {
				arrayAppend(result.errors, "The phone number can only have digits, spaces and + ( ) . -");
			}
		}
		if (not isNew) {
			existing = ormExecuteQuery("FROM LocationOption WHERE LocationOptionId = :id AND BlogRef = :blogId", { id = javacast("int", d.locationOptionId), blogId = javacast("int", application.BlogDbObj.getBlogId()) });
			if (not arrayLen(existing)) {
				arrayAppend(result.errors, "That location no longer exists.");
			}
		}
		if (arrayLen(result.errors)) {
			return result;
		}

		transaction {
			if (isNew) {
				entity = entityNew("LocationOption");
				entity.setBlogRef(application.BlogDbObj.getBlogId());
				entity.setCreated(now());
			} else {
				entity = existing[1];
			}
			entity.setKind(kind);
			entity.setLabel(label);
			// Only the details for the chosen kind are kept, so switching kind never leaves an old address or link behind.
			entity.setVenueName(kind eq "inPerson" ? left(trim(structKeyExists(d, "venueName") ? d.venueName : ""), 255) : "");
			entity.setAddress(kind eq "inPerson" ? address : "");
			entity.setOnlineLinkMode(onlineLinkMode);
			entity.setOnlineUrl(kind eq "online" and onlineLinkMode eq "fixed" ? onlineUrl : "");
			entity.setPhoneDirection(phoneDirection);
			entity.setPhoneNumber(kind eq "phone" and phoneDirection eq "youCall" ? phoneNumber : "");
			entity.setInstructions(left(trim(replace(structKeyExists(d, "instructions") ? d.instructions : "", chr(13), "", "all")), 2000));
			entity.setActive(isTrue(structKeyExists(d, "active") ? d.active : true, true));
			entity.setSortOrder(structKeyExists(d, "sortOrder") and isNumeric(d.sortOrder) ? int(d.sortOrder) : 0);
			entity.setDate(now());
			entitySave(entity);
		}

		result.success = true;
		result.locationOptionId = entity.getLocationOptionId();
		return result;
	}

	public boolean function deleteLocation(required numeric locationOptionId) output="false"
			hint="Deletes a location of this blog. (Once booking types use locations, a location in use will be turned off instead - see the booking types step.)" {
		var found = ormExecuteQuery("FROM LocationOption WHERE LocationOptionId = :id AND BlogRef = :blogId", { id = javacast("int", arguments.locationOptionId), blogId = javacast("int", application.BlogDbObj.getBlogId()) });
		if (not arrayLen(found)) {
			return false;
		}
		transaction {
			entityDelete(found[1]);
		}
		return true;
	}

	/* ********************************************************************************************************************
		What visitors see
	********************************************************************************************************************* */

	public string function getMapUrl(required struct location) output="false"
			hint="A link that opens the address in the visitor's map app (Google Maps' universal search link, which phones hand to their own map app)." {
		var query = trim(arguments.location.venueName & " " & reReplace(arguments.location.address, "\s+", " ", "all"));
		if (arguments.location.kind neq "inPerson" or not len(query)) {
			return "";
		}
		return "https://www.google.com/maps/search/?api=1&query=" & encodeForUrl(query);
	}

	public string function getSummary(required struct location) output="false"
			hint="One line of plain text about how and where people meet, for the admin list, eg. 'In person: 123 Main St, Seattle' or 'Online: link emailed before the meeting'." {
		var l = arguments.location;
		switch (l.kind) {
			case "online":
				return "Online: " & (l.onlineLinkMode eq "later" ? "link emailed before the meeting" : l.onlineUrl);
			case "phone":
				return "Phone: " & (l.phoneDirection eq "youCall" ? "the visitor calls " & l.phoneNumber : "you call the visitor");
			default:
				return "In person: " & trim((len(l.venueName) ? l.venueName & ", " : "") & reReplace(l.address, "\s*\n\s*", ", ", "all"));
		}
	}

	public string function getDetailsHtml(required struct location, string language="" hint="The visitor's; empty is the page's.") output="false"
			hint="The details for this way to meet, as HTML for a confirmation page or email: the address and a map link, the meeting link, or the phone arrangement, then the instructions. Every value is encoded here." {
		var l = arguments.location;
		var html = "";
		var mapUrl = getMapUrl(l);
		switch (l.kind) {
			case "online":
				if (l.onlineLinkMode eq "later") {
					html = "<p>" & encodeForHtml(application.blog.t("location.onlineLater", {}, arguments.language)) & "</p>";
				} else {
					html = '<p>' & replace(encodeForHtml(application.blog.t("location.online", {}, arguments.language)), encodeForHtml("{link}"), '<a href="' & encodeForHtmlAttribute(l.onlineUrl) & '">' & encodeForHtml(l.onlineUrl) & '</a>') & '</p>';
				}
				break;
			case "phone":
				if (l.phoneDirection eq "youCall") {
					html = '<p>' & replace(encodeForHtml(application.blog.t("location.youCall", {}, arguments.language)), encodeForHtml("{phone}"), '<a href="tel:' & encodeForHtmlAttribute(reReplace(l.phoneNumber, "[^0-9+]", "", "all")) & '">' & encodeForHtml(l.phoneNumber) & '</a>') & '</p>';
				} else {
					html = "<p>" & encodeForHtml(application.blog.t("location.weCall", {}, arguments.language)) & "</p>";
				}
				break;
			default:
				html = "<p>" & (len(l.venueName) ? "<b>" & encodeForHtml(l.venueName) & "</b><br/>" : "") & encodeLines(l.address) & "</p>";
				if (len(mapUrl)) {
					html = html & '<p><a href="' & encodeForHtmlAttribute(mapUrl) & '">' & encodeForHtml(application.blog.t("location.maps", {}, arguments.language)) & '</a></p>';
				}
		}
		if (len(l.instructions)) {
			html = html & "<p>" & encodeLines(l.instructions) & "</p>";
		}
		return html;
	}

	/* ********************************************************************************************************************
		Helpers
	********************************************************************************************************************* */

	private string function encodeLines(required string text) output="false"
			hint="Encodes text for HTML and keeps its line breaks as <br/>. Adobe ColdFusion's encodeForHtml turns a newline into &##xa;, Lucee's leaves it as it is (2026-10-14), so both are handled." {
		return replace(replaceNoCase(encodeForHtml(replace(arguments.text, chr(13), "", "all")), "&##xa;", chr(10), "all"), chr(10), "<br/>", "all");
	}

	private string function valueOrEmpty(value) output="false"
			hint="A property value, or an empty string when it is NULL (rows from before a column existed)." {
		if (isNull(arguments.value)) {
			return "";
		}
		return arguments.value;
	}

	private boolean function isTrue(value, boolean defaultValue=false) output="false"
			hint="A boolean property, with a default for NULL." {
		if (isNull(arguments.value) or not isBoolean(arguments.value)) {
			return arguments.defaultValue;
		}
		return arguments.value;
	}

}
