<cfsilent>
<!--- A pod's own content saved in Themes > Content, without the box and title the sidebar already puts around it (2026-12-13).
The starting code the editor shows for the Download, Subscribe and CfBlogs feed pods (models/DefaultContent.cfc) has the pod's box
and title in it, and pods/index.cfm draws that box and title too, so a pod saved from it showed its title twice. When the saved
content starts with that box and an <h3 class="topContent"> title, they are taken off here; anything else is shown as it was saved.
Expects contentOutputData; changes only it. --->
<cfscript>
	podCustom = trim(contentOutputData);
	podOpen = '^<(div|span)[^>]*class="[^"]*(widget|innerContentContainer)[^"]*"[^>]*>\s*';
	podInner = '^<span[^>]*class="[^"]*innerContentContainer[^"]*"[^>]*>\s*';
	if (reFindNoCase(podOpen & '(<span[^>]*class="[^"]*innerContentContainer[^"]*"[^>]*>\s*)?<h3[^>]*class="[^"]*topContent', podCustom)) {
		podWrappers = 1;
		podCustom = reReplaceNoCase(podCustom, podOpen, '');
		if (reFindNoCase(podInner, podCustom)) {
			podWrappers = 2;
			podCustom = reReplaceNoCase(podCustom, podInner, '');
		}
		podCustom = reReplaceNoCase(podCustom, '^<h3[^>]*>[\s\S]*?</h3>\s*', '');
		for (podWrapper = 1; podWrapper lte podWrappers; podWrapper++) {
			podCustom = reReplaceNoCase(podCustom, '\s*</(div|span)>\s*$', '');
		}
		contentOutputData = podCustom;
	}
</cfscript>
</cfsilent>
