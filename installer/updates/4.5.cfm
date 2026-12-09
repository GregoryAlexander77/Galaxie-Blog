<!--- description: Marks existing records as blog posts (not pages) and sets the visitor log options on blogs that never had them. --->
<!--- This used to be part of the update logic in ProxyController.cfc. Values are only set when they are empty, which they are when these columns were first added. It used to set them on every blog, which reset the user's own log retention settings. --->
<cfscript>
	cfquery(name="updatePost", dbtype="hql") {
		writeOutput(" UPDATE Post
			SET IsBlogPost = ");
		cfqueryparam(value="1", cfsqltype="bit");
		writeOutput(" ,
			IsPage = ");
		cfqueryparam(value="0", cfsqltype="bit");
		writeOutput(" WHERE IsPage IS NULL ");
	}
	cfquery(name="updateLogVisitors", dbtype="hql") {
		writeOutput(" UPDATE BlogOption
			SET LogVisitors = ");
		cfqueryparam(value="1", cfsqltype="bit");
		writeOutput(" WHERE LogVisitors IS NULL ");
	}
	cfquery(name="updateMonthsToRetainVisitorLog", dbtype="hql") {
		writeOutput(" UPDATE BlogOption
			SET MonthsToRetainVisitorLog = ");
		cfqueryparam(value="1", cfsqltype="integer");
		writeOutput(" WHERE MonthsToRetainVisitorLog IS NULL ");
	}
	cfquery(name="updateMonthsToRetainAdminLog", dbtype="hql") {
		writeOutput(" UPDATE BlogOption
			SET MonthsToRetainAdminLog = ");
		cfqueryparam(value="12", cfsqltype="integer");
		writeOutput(" WHERE MonthsToRetainAdminLog IS NULL ");
	}
	cfquery(name="updateSendDiagnostics", dbtype="hql") {
		writeOutput(" UPDATE BlogOption
			SET SendDiagnostics = ");
		cfqueryparam(value="1", cfsqltype="bit");
		writeOutput(" WHERE SendDiagnostics IS NULL ");
	}
</cfscript>
