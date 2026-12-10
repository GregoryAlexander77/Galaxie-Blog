<cfsetting enablecfoutputonly=true>
<cfprocessingdirective pageencoding="utf-8">
<!---
	Name         : /client/admin/filemanager.cfm
	Author       : Raymond Camden 
	Created      : 09/14/06
	Last Updated : 6/10/2019
	History      : Removed UDF to udf.cfm (rkc 11/29/06)
				 : Check filebrowse prop (rkc 12/12/06)
				 : Security fix (rkc 3/9/07)
				 : Added new pointers to the UDF (ga).
--->

<!---<cfif not application.filebrowse>
	<cflocation url="index.cfm" addToken="false">
</cfif>--->

<cfscript>
	rootDirectory = getDirectoryFromPath(getCurrentTemplatePath());
	rootDirectory = reReplaceNoCase(rootDirectory, "[\\/]admin", "");
	param name="url.dir" default="/";
	// do not allow any ..
	if (find("..", url.dir)) {
		url.dir = "/";
	}
	currentDirectory = rootDirectory & url.dir;
	if (structKeyExists(url, "download")) {
		fullfile = currentDirectory & url.download;
		if (fileExists(fullFile)) {
			cfheader(name="Content-disposition", value="attachment;filename=#url.download#");
			cfcontent(file=fullfile, type="application/unknown");
		}
	}
	if (structKeyExists(url, "delete")) {
		fullfile = currentDirectory & url.delete;
		if (fileExists(fullFile)) {
			cffile(action="delete", file=fullfile);
		}
	}
	if (structKeyExists(form, "cancel")) {
		location(url="index.cfm", addToken="false");
	}
	if (structKeyExists(form, "fileupload")) {
		cffile(action="upload", filefield="form.newfile", destination=currentDirectory, nameconflict="overwrite");
	}
</cfscript>

<!---<cfmodule template="../tags/adminlayout.cfm" title="File Manager">--->

	<cfoutput>
	<p>This tool lets you manage the files on your blog.</p>
	<blockquote class="k-notification-warning"><p><b>Deletes are final.</b> A deleted file can't be brought back, and deleting the wrong one can break your site.</p></blockquote>
	</cfoutput>
	
	<cfif structKeyExists(variables, "errors") and arrayLen(errors)>
		<cfoutput>
		<div class="errors">
		Please correct the following error(s):
		<ul>
		<cfloop index="x" from="1" to="#arrayLen(errors)#">
		<li>#errors[x]#</li>
		</cfloop>
		</ul>
		</div>
		</cfoutput>
	</cfif>

	<cfdirectory name="files" directory="#currentDirectory#" sort="type asc">
	
	<cfoutput>
	<table border="1" width="100%">
		<tr bgcolor="##e0e0e0">
			<td colspan="3"><b>Current Directory:</b> #url.dir#</td>
			<td align="center">
			<cfif url.dir is not "/">
			<cfset higherdir = replace(url.dir, "/" & listLast(currentDirectory, "/"), "")>
			<a href="filemanager.cfm?dir=#higherdir#"><img src="#application.rooturl#/images/arrow_up.png" title="Go up one directory" border="0"></a>
			<cfelse>
			&nbsp;
			</cfif>
			</td>
		</tr>
		<cfloop query="files">
		<tr <cfif currentRow mod 2>bgcolor="##fffecf"</cfif>>
			<td>
			<cfif type is "Dir">
				<img src="#application.rooturl#/images/folder.png"> <a href="filemanager.cfm?dir=#url.dir##urlencodedformat(name)#/">#name#</a>
			<cfelse>
				<cfscript>
					switch (listLast(name,".")) {
						case "xls":
						case "ods":
							img = "page_white_excel.png";
							break;
						case "ppt":
							img = "page_white_powerpoint.png";
							break;
						case "doc":
						case "odt":
							img = "page_white_word.png";
							break;
						case "cfm":
							img = "page_white_coldfusion.png";
							break;
						case "zip":
							img = "page_white_compressed.png";
							break;
						case "gif":
						case "jpg":
						case "png":
							img = "photo.png";
							break;
						default:
							img = "page_white_text.png";
							break;
					}
				</cfscript>

				<img src="#application.rooturl#/images/#img#"> #name#

			</cfif>
			</td>
			<td><!---<cfif type is not "Dir">#kbytes(size)#<cfelse>&nbsp;</cfif>---></td>
			<td>#dateFormat(datelastmodified)# #timeFormat(datelastmodified)#</td>
			<td width="50" align="center">
			<cfif type is not "Dir">
				<a href="filemanager.cfm?dir=#urlencodedformat(url.dir)#&download=#urlEncodedFormat(name)#"><img src="#application.rooturl#/images/disk.png" border="0" title="Download"></a>
				<a href="filemanager.cfm?dir=#urlencodedformat(url.dir)#&delete=#urlEncodedFormat(name)#" onClick="return confirm('Are you sure?')"><img src="#application.rooturl#/images/bin_closed.png" border="0" title="Delete"></a>
			<cfelse>
				&nbsp;
			</cfif>
			</td>
		</tr>
		</cfloop>
		<tr>
			<td colspan="4" align="right">
			<form action="filemanager.cfm?dir=#urlencodedformat(url.dir)#" method="post" enctype="multipart/form-data">
			<input type="file" name="newfile"> <input type="submit" name="fileupload" value="Upload File">
			</form>
			</td>
		</tr>
	</table>
	</cfoutput>
		
<!---</cfmodule>--->

<cfsetting enablecfoutputonly=false>