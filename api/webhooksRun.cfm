<cfprocessingdirective pageencoding="utf-8">
<cfsetting showdebugoutput="false" requesttimeout="120">
<!---
Webhooks (2026-11-22). Called every minute by the blog's recurring task galaxieWebhooks<blogId> (Webhooks.cfc ensureTask, made when
the first webhook is saved), the same way booking reminders use bookingReminders.cfm. Sends each delivery that is due for a try
(the first try normally goes straight away in the background; this catches the retries and any that didn't start). Calling it at
other times does no harm: it only ever sends deliveries that are due.
--->
<cfif structKeyExists(application, "blog") and structKeyExists(application.blog, "webhooks")>
	<!--- Errors counted in the last 5 minutes are told now, even when no admin page is open (2026-11-23). --->
	<cfscript>
		try {
			application.blog.visitors.flushErrorNotice();
		} catch (any cfcatch) {
		}
		webhooksSent = application.blog.webhooks.runDue();
		cfcontent(reset="true", type="text/plain");
	</cfscript><cfoutput>webhook deliveries sent: #webhooksSent#</cfoutput>
</cfif>
