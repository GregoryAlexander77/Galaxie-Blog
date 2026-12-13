<!--- The Follow pod (2026-12-13): pods/index.cfm sets followProfiles ([{ key, label, icon, url }], in the owner's order) and followNames
(a list with each site's name, or a row of round icons like the share buttons). rel="me": the same link Mastodon looks for in the head.
The look is in blogContentCss.cfm (.galaxieFollow). --->
<cfoutput><ul class="galaxieFollow<cfif followNames> galaxieFollowNames</cfif>">
<cfloop array="#followProfiles#" index="followProfile">
	<li><a class="galaxieFollowLink" href="#encodeForHtmlAttribute(followProfile.url)#" target="_blank" rel="me noopener" title="#encodeForHtmlAttribute(followProfile.label)#"<cfif not followNames> aria-label="#encodeForHtmlAttribute(followProfile.label)#"</cfif>><i class="#followProfile.icon#" aria-hidden="true"></i><cfif followNames><span>#encodeForHtml(followProfile.label)#</span></cfif></a></li>
</cfloop>
</ul></cfoutput>
