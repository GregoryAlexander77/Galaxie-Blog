<cfsilent>
<!---
	One-time repair (2026-12-06, owner): the Post Header, Post JavaScript and JSON-LD windows send their code as "galaxie64:" and
	base64 (blogJsContent.cfm bypassScriptProtection), and from 5.03 the server saved it that way without decoding it, so a post's
	header directives, JavaScript and JSON-LD that were saved in those windows stopped working. ProxyController.cfc now decodes them
	on save; this page decodes the ones already stored.

	Open it once while signed in as an administrator (EditPost). It first lists what it would change and changes nothing. The
	"Repair" button decodes them and lists each post it fixed. A value saved twice in that state (galaxie64: inside galaxie64:) is
	decoded until it is plain. A value that cannot be decoded is left as it is and listed. Safe to open again: once repaired,
	nothing starts with galaxie64: and the list is empty. It can be deleted after it has been used on the site.
--->
<cfscript>
	allowed = application.Udf.isLoggedIn() and structKeyExists(session, "capabilityList") and listFindNoCase(session.capabilityList, "EditPost");
	if (not allowed) {
		cfheader(statuscode="404");
		// statuscode only: Adobe ColdFusion 2025 does not take statustext.
		abort;
	}
	columns = "PostHeader,JavaScript,JsonLd";
	doRepair = cgi.request_method eq "POST" and isDefined("form.repairToken") and isDefined("session.repairEncodedPostCodeToken") and form.repairToken eq session.repairEncodedPostCodeToken;
	session.repairEncodedPostCodeToken = createUUID();
	decodeFully = function(text) {
		var s = arguments.text;
		var i = 0;
		for (i = 1; i lte 5 and left(s, 10) eq "galaxie64:"; i++) {
			s = application.Udf.unpackFromBrowser(s);
		}
		return s;
	};
	results = [];
	for (post in entityLoad('Post')) {
		changed = false;
		cfloop(list=columns, index="column") {
			value = invoke(post, "get" & column);
			if (not isNull(value) and isSimpleValue(value) and left(value, 10) eq "galaxie64:") {
				row = { postId = post.getPostId(), title = post.getTitle(), column = column, status = "", before = value, after = "" };
				try {
					row.after = decodeFully(value);
					if (doRepair) {
						invoke(post, "set" & column, [ row.after ]);
						changed = true;
						row.status = "Repaired";
					} else {
						row.status = "Will be repaired";
					}
				} catch (any cfcatch) {
					row.status = "Could not be decoded, left as it is";
				}
				arrayAppend(results, row);
			}
		}
		if (changed) {
			entitySave(post);
		}
	}
	if (doRepair) {
		ormFlush();
	}
</cfscript>
</cfsilent><!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="robots" content="noindex">
<title>Repair post code saved as galaxie64</title>
<style>
	body { font-family: Arial, sans-serif; margin: 24px; color: #222; }
	table { border-collapse: collapse; width: 100%; }
	th, td { border: 1px solid #ccc; padding: 6px; vertical-align: top; text-align: left; font-size: 13px; }
	pre { white-space: pre-wrap; word-break: break-all; margin: 0; max-height: 160px; overflow: auto; }
	button { font-size: 15px; padding: 8px 16px; }
</style>
</head>
<body>
<cfoutput>
<h1>Repair post code saved as galaxie64</h1>
<cfif not arrayLen(results)>
	<p><cfif doRepair>Nothing left to repair.<cfelse>Nothing to repair: no post's header, JavaScript or JSON-LD starts with galaxie64:.</cfif></p>
<cfelse>
	<p><cfif doRepair>Done. #arrayLen(results)# value(s) below.<cfelse>#arrayLen(results)# value(s) will be decoded. Nothing has been changed yet.</cfif></p>
	<cfif not doRepair>
		<form method="post">
			<input type="hidden" name="repairToken" value="#encodeForHtmlAttribute(session.repairEncodedPostCodeToken)#">
			<button type="submit">Repair</button>
		</form>
		<br>
	</cfif>
	<table>
		<tr><th>Post</th><th>Window</th><th>Status</th><th>Decoded code</th></tr>
		<cfloop array="#results#" index="row">
			<tr>
				<td>#encodeForHtml(row.postId)#: #encodeForHtml(row.title)#</td>
				<td>#row.column eq "PostHeader" ? "Post Header" : (row.column eq "JavaScript" ? "Post JavaScript" : "JSON-LD")#</td>
				<td>#encodeForHtml(row.status)#</td>
				<td><pre>#encodeForHtml(len(row.after) ? row.after : (len(row.status) and left(row.status, 5) eq "Could" ? row.before : "(empty)"))#</pre></td>
			</tr>
		</cfloop>
	</table>
</cfif>
</cfoutput>
</body>
</html>
