<!---
	The installer's saves (5.0, 2026-10-20): the wizard (index.cfm) sends each step here and gets JSON back. It does what the old
	step pages did - step3SaveSiteInfo.cfm, step5SaveDatabase.cfm and step7Post.cfm - each value kept in the session (so the
	wizard can show it again) and written to galaxie.ini.cfm, which the blog reads when it installs itself.

	step=site      blogUrl, blogTitle
	step=database  dsn, databaseType - only a datasource that exists, connects and has no blog in it (dsnCheck.cfm)
	step=account   firstName, lastName, profileDisplayName, email, website, userName, password, confirmPassword,
	               securityAnswer1-3. Checks the site and database steps again, then returns installUrl: the blog's
	               index.cfm?init=1&install=true, which builds the database and runs ../insertData.cfm (it needs a new request,
	               so that ORM starts with the datasource just saved). insertData.cfm empties the password and answers from
	               galaxie.ini.cfm once the administrator is saved.
	Returns { success, message, field, installUrl }; field names the input a message is about.
--->
<cfsetting showdebugoutput="false">
<cfinclude template="dsnCheck.cfm">
<cfscript>
	param name="form.step" default="";
	response = { "success": false, "message": "", "field": "", "installUrl": "" };
	string function formValue(required string name, numeric maxLength="255") output="false" {
		return structKeyExists(form, arguments.name) ? left(trim(form[arguments.name]), arguments.maxLength) : "";
	}

	void function saveValue(required string name, required string value) output="false" hint="Keeps a value in the session and in galaxie.ini.cfm." {
		session[arguments.name] = arguments.value;
		setProfileString(application.iniFile, "default", arguments.name, arguments.value);
	}

	switch (form.step) {
		case "site":
			blogTitle = formValue("blogTitle", 125);
			blogUrl = formValue("blogUrl", 500);
			// The address the blog builds every link from: a scheme, no page name, then /index.cfm (as the old step 3 saved it).
			if (len(blogUrl) and not reFindNoCase("^https?://", blogUrl)) {
				blogUrl = (cgi.https eq "on" ? "https://" : "http://") & blogUrl;
			}
			blogUrl = reReplaceNoCase(blogUrl, "/index\.cfm$", "");
			blogUrl = reReplace(blogUrl, "/+$", "");
			if (not reFindNoCase("^https?://[a-z0-9.-]+(:[0-9]+)?(/[^\s?##]*)?$", blogUrl)) {
				response.message = "Please enter your site's address, such as https://www.example.com";
				response.field = "blogUrl";
			} else if (not len(blogTitle)) {
				response.message = "Please enter your site's name.";
				response.field = "blogTitle";
			} else {
				saveValue("useSsl", left(blogUrl, 8) eq "https://");
				saveValue("blogTitle", blogTitle);
				saveValue("blogUrl", blogUrl & "/index.cfm");
				response.success = true;
			}
			break;
		case "database":
			dsn = formValue("dsn", 100);
			databaseType = formValue("databaseType", 30);
			problem = getInstallDsnProblem(dsn);
			if (not listFindNoCase("sqlServer,mySql,postgre,oracle,sqlite,db2,apacheDerby,sybase", databaseType)) {
				response.message = "Please choose your database.";
				response.field = "databaseType";
			} else if (len(problem)) {
				response.message = problem;
				response.field = "dsn";
			} else {
				saveValue("dsn", dsn);
				saveValue("databaseType", databaseType);
				response.success = true;
				response.message = "Connected. The database is empty and ready.";
			}
			break;
		case "account":
			values = {};
			cfloop(list="firstName,lastName,profileDisplayName,email,website,userName,securityAnswer1,securityAnswer2,securityAnswer3", index="name") {
				values[name] = formValue(name);
			}
			password = structKeyExists(form, "password") ? left(form.password, 50) : "";
			confirmPassword = structKeyExists(form, "confirmPassword") ? left(form.confirmPassword, 50) : "";
			// Each in turn, so the wizard can point at the field.
			if (not len(values.firstName)) {
				response.message = "Please enter your first name.";
				response.field = "firstName";
			} else if (not len(values.lastName)) {
				response.message = "Please enter your last name.";
				response.field = "lastName";
			} else if (not isValid("email", values.email)) {
				response.message = "Please enter your email address.";
				response.field = "email";
			} else if (len(values.website) and not reFindNoCase("^https?://", values.website)) {
				response.message = "A website address starts with https:// or http://.";
				response.field = "website";
			} else if (not reFind("^[A-Za-z0-9._@-]{3,50}$", values.userName)) {
				response.message = "A user name is 3 to 50 letters, numbers, dots, dashes or underscores.";
				response.field = "userName";
			} else if (len(password) lt 8 or not reFind("[^A-Za-z]", password)) {
				response.message = "Please use a password of at least 8 characters, with a number or symbol.";
				response.field = "password";
			} else if (compare(password, confirmPassword) neq 0) {
				response.message = "The two passwords are different.";
				response.field = "confirmPassword";
			} else if (not len(values.securityAnswer1)) {
				response.message = "Please answer each question; they let you reset a forgotten password.";
				response.field = "securityAnswer1";
			} else if (not len(values.securityAnswer2)) {
				response.message = "Please answer each question; they let you reset a forgotten password.";
				response.field = "securityAnswer2";
			} else if (not len(values.securityAnswer3)) {
				response.message = "Please answer each question; they let you reset a forgotten password.";
				response.field = "securityAnswer3";
				// The earlier steps, again: the install must not start without them.
			} else if (not len(getProfileString(application.iniFile, "default", "blogUrl")) or not len(getProfileString(application.iniFile, "default", "blogTitle"))) {
				response.message = "Your site's address and name are missing. Go back to Your site.";
			} else if (len(getInstallDsnProblem(getProfileString(application.iniFile, "default", "dsn")))) {
				response.message = getInstallDsnProblem(getProfileString(application.iniFile, "default", "dsn")) & " Go back to Database.";
			} else {
				for (name in values) {
					saveValue(name, values[name]);
				}
				// For the install only: insertData.cfm hashes it into the administrator and then empties it from galaxie.ini.cfm.
				setProfileString(application.iniFile, "default", "password", password);
				response.success = true;
				response.installUrl = "../../index.cfm?init=1&install=true";
			}
			break;
		default:
			response.message = "Unknown step.";
			break;
	}
	cfcontent(type="application/json; charset=utf-8", reset="true");
</cfscript><cfoutput>#serializeJSON(response)#</cfoutput>
