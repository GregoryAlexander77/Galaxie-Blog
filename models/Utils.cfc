// Name         : utils
// Author       : Raymond Camden/Gregory Alexander
// Created      : A long time ago in a galaxy far, far away
// Last Updated : January 14, 2008
// History      : Reset history for version 4.0
// 			 : Added this header, and moved coloredCode in (rkc 9/22/05)
// 			 : Added Mail (rkc 7/7/06)
// 			 : Added getResource (rkc 8/20/06)
// 			 : fix in the comment area, not from me, but I forget who did it (rkc 1/18/08)
// 			 : Gregory hardcoded the email vars so that we don't need to pass in the user name and password every time we send out an email
// Purpose		 : Utilities
// Note:		 : I need to move this to the cfc directory in the next version.
component displayName="Utils" output="false" hint="Utility functions for the Blog" {

	public string function configParam(required string iniFile, required string name, required string key) output="false" hint="Basically says, try to get name.key in ini file, and if not, default to default.key. Also support %default% expansion, which just means replace with default value" {
		var result = getProfileString(inifile,name,key);
		if (result eq "") {
			result = getProfileString(inifile,"Default",key);
		}
		return result;
	}

	public void function mail(required string to, string from=application.BlogDbObj.getBlogEmail(), required string subject, required string body, string cc=application.BlogDbObj.getCcEmailAddress(), string bcc="", string mailServer=application.BlogDbObj.getBlogMailServer(), string mailUsername=application.BlogDbObj.getBlogMailServerUserName(), string mailPassword=application.BlogDbObj.getBlogMailServerPassword(), string failTo=application.BlogDbObj.getBlogEmailFailToAddress(), string replyTo="" hint="Where a reply goes, eg. the visitor who wrote through a contact form (2026-10-16). Empty = the sender.", string type="html", string attachmentName="", string attachmentContent="", string attachmentType="text/plain", string kind="" hint="What the email is, for the Email Log (2026-10-31); empty: worked out from the function that sent it (EmailLog.cfc).") output="false" hint="This function handles the funky auth mail versus non auth mail. All mail ops for app should eventually go through this." {
		// An optional attached file made from text, eg. a calendar (.ics) invite (2026-10-15).
		// Detemine if the blog email address is set up
		if (application.BlogDbObj.getBlogEmail() eq '') {
			writeOutput("
			Please set up the blog email address using the admin interfaces.
			");
			abort;
		}
		// timeout="10" (2026-10-27): a mail server that doesn't answer made the page that sent the email (a contact message, the
		// copy of an error) wait until it ran out of time - gregorysblog.org, with no mail settings yet.
		// Every email goes in the Email Log (2026-10-31, EmailLog.cfc): when, to whom, what kind, the subject, sent or failed - never
		// the message. "Sent" means the mail server (or ColdFusion's mail spool) took it.
		try {
			if (arguments.mailserver is "") {
				cfmail(to=arguments.to, from=arguments.from, replyto=len(arguments.replyTo) ? arguments.replyTo : arguments.from, cc=arguments.cc, bcc=arguments.bcc, subject=arguments.subject, type=arguments.type, timeout="10", failto=arguments.failto) {
					writeOutput("#arguments.body#");
					if (len(arguments.attachmentContent)) {
						cfmailparam(file=arguments.attachmentName, content=arguments.attachmentContent, type=arguments.attachmentType);
					}
				}
			} else {
				cfmail(to=arguments.to, from=arguments.from, replyto=len(arguments.replyTo) ? arguments.replyTo : arguments.from, cc=arguments.cc, bcc=arguments.bcc, subject=arguments.subject, type=arguments.type, server=arguments.mailserver, username=arguments.mailusername, password=arguments.mailpassword, timeout="10", failto=arguments.failto) {
					writeOutput("#arguments.body#");
					if (len(arguments.attachmentContent)) {
						cfmailparam(file=arguments.attachmentName, content=arguments.attachmentContent, type=arguments.attachmentType);
					}
				}
			}
		} catch (any cfcatch) {
			// Kept before logging, so the caller gets the mail error itself, not one from the log.
			var mailError = cfcatch;
			try {
				application.blog.getEmailLog().add(to = arguments.to, subject = arguments.subject, status = "Failed", kind = arguments.kind, errorMessage = mailError.message);
			} catch (any cfcatch) {
			}
			throw(object=mailError);
		}
		try {
			application.blog.getEmailLog().add(to = arguments.to, subject = arguments.subject, status = "Sent", kind = arguments.kind);
		} catch (any cfcatch) {
		}
	}

	public void function throw(string message="") output="false" hint="Throws errors." {
		throw(type="blog.cfc", message=arguments.message);
	}

	public string function htmlToPlainText(required string input) output="false" hint="Sanitizes a string from having HTML by replacing common entites and remove the others." {
		// // remove html tags (do this first to avoid issues after replacing < & >) //
		arguments.input = reReplace(arguments.input, "<[^>]+>", "", "all");
		// // replace the ellipse entity with three periods //
		arguments.input = replace(arguments.input, "&hellip;", "...", "all");
		// // replace the em-dashes with two dashes //
		arguments.input = reReplace(arguments.input, "(&mdash;)|(&##8212;)|(&##151;)", "--", "all");
		// // replace the < entity with the real character //
		arguments.input = replace(arguments.input, "&lt;", "<", "all");
		// // replace the > entity with the real character //
		arguments.input = replace(arguments.input, "&gt;", ">", "all");
		// // replace the & entity with the real character //
		arguments.input = replace(arguments.input, "&amp;", "&", "all");
		// // remove all other html entities //
		arguments.input = reReplace(arguments.input, "(&##[0-9]+;)|(&[A-Za-z]+;)", "", "all");
		return arguments.input;
	}

	public string function fixUrl(required string url) output="false" hint="Ensures a URL is properly formatted." {
		return reReplace(arguments.url, "\/{2,}", "/", "all");
	}
}
