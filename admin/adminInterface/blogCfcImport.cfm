	<table>
		<tr>
			<td valign="top"><img src="<cfoutput>#application.baseUrl#</cfoutput>/images/icons/import.jpg"></td>
			<td>
				<p>Imports a BlogCFC or Galaxie Blog 1 blog: its posts, categories, comments, related posts and subscribers.</p>
				<ol>
					<li>On a server that can reach your old database, set the DSN at the top of <cfoutput>#application.baseUrl#</cfoutput>/tools/data/generateBlogCfcDataFiles.cfm and run it.</li>
					<li>Upload the files it makes to <cfoutput>#application.baseUrl#</cfoutput>/tools/data/files/blogCfcImport, and your old pictures to <cfoutput>#application.baseUrl#</cfoutput>/enclosures/.</li>
					<li>Enter this blog's DSN at the top of <cfoutput>#application.baseUrl#</cfoutput>/tools/data/importBlogCfc.cfm, then click Proceed. You can run it again: it updates instead of copying.</li>
				</ol>
				<p><a href="https://galaxieblog.org/backup-import-and-export#blogcfc" target="_blank" rel="noopener">The steps in full, and what to do about time-outs</a></p>
			</td>
		</tr>
	</table>
		<p><a href="<cfoutput>#application.baseUrl#</cfoutput>/tools/data/importBlogCfc.cfm" target="_blank" rel="noopener noreferrer"><button class="k-button k-primary">Proceed</button></a></p>