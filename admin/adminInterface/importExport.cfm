<!--- Import and Export (window 41, 2026-11-17, owner): back up the blog's content as a Galaxie Blog package (a .zip), and import -
a package (a backup, or a blog moved from another server) or another blog's content (BlogCFC now, WordPress next). Every source
becomes the same package, shown in the import window before anything is saved. The work is in
models/BlogPackage.cfc and models/importers/; api/Settings.cfc exportBlogPackage, openBlogPackage, readBlogCfc,
importBlogPackageStep, discardBlogPackage. The older two-step BlogCFC import is still window 129, no longer linked here (owner, 2026-11-18). --->
<cfscript>
	blockClass = HtmlUtilsObj.getKendoClass('');
	exportUrl = application.baseUrl & "/api/Settings.cfc?method=exportBlogPackage&csrfToken=" & encodeForUrl(csrfToken);
</cfscript>
<style>
	#importExportPanelBar, #importExportPanelBar .k-item, #importExportPanelBar .k-link, #importExportPanelBar .k-header, #importExportPanelBar .k-content,
	#importExportPanelBar > .k-item > *, #importExportPanelBar > .k-item > * > * { border: none !important; box-shadow: none !important; background-image: none !important; }
	#importExportPanelBar .importPanel { padding: 12px 15px; }
	<!--- The rule above also takes the thin line between rows away; put it back. --->
	#importExportPanelBar td.border { border-top: 1px solid rgba(128,128,128,.45) !important; }
	#importExportPanelBar .k-form-hint { font-size: inherit; }
</style>
<cfoutput>
<ul id="importExportPanelBar">
<li>
	Back up your blog
	<div><div class="importPanel">
<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<tr><td colspan="2" class="#blockClass#">Downloads your posts, pages, categories, tags and comments, with the pictures they use, as one .zip file. It also has the blog's languages and your own wording for its text. Keep it somewhere safe, or import it below on another Galaxie Blog to move your blog to a new server or database. It can take a minute on a big blog.</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">Backup:</td>
		<td class="#blockClass#">
			<a id="packageExportLink" class="k-button k-primary" href="#exportUrl#" download title="Download your posts, pages, comments and pictures as one .zip file"><i class="fas fa-file-archive"></i>&nbsp; Download a backup</a>
			<span id="packageExportStatus" class="k-form-hint"></span>
			<!--- The backup's progress (2026-12-19, owner): the same plain bar as the import's, while the server makes the zip. --->
			<div id="packageExportProgressBox" style="display: none; margin-top: 8px; width: 95%; height: 14px; border: 1px solid rgba(128,128,128,.5); border-radius: 7px; overflow: hidden;" role="progressbar" aria-label="Making your backup" aria-valuemin="0" aria-valuemax="100" aria-valuenow="0"><div id="packageExportProgress" class="k-state-selected" style="width: 0; height: 100%; transition: width .4s ease-out;"></div></div>
		</td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><blockquote class="k-notification-warning"><p>Not in the backup yet: your settings, themes, menus, scenes, forms, users' passwords, members, bookings and the shop. Make a database backup too, as you do now. <a href="https://galaxieblog.org/backup-import-and-export##backup" target="_blank" rel="noopener">Learn more</a></p></blockquote></td></tr>

</table>
	</div></div>
</li>
<li>
	Import a Galaxie Blog package
	<div><div class="importPanel">
<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<tr><td colspan="2" class="#blockClass#">Choose a package (.zip): a backup from above, or one from another Galaxie Blog. A window then shows what's in it, before anything is saved.</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">Package:</td>
		<td class="#blockClass#">
			<input type="file" id="packageFile" accept=".zip,application/zip" style="display: none;">
			<button type="button" id="packageChoose" class="k-button k-primary sourceButton" title="Pick a .zip package to see what it holds; nothing is saved yet">Choose a package</button>
			<span id="packageStatus" class="k-form-hint"></span>
		</td>
	</tr>

</table>
	</div></div>
</li>
<li>
	Import from BlogCFC
	<div><div class="importPanel">
<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<tr><td colspan="2" class="#blockClass#">Brings in a BlogCFC blog's entries, pages, categories, related entries and comments, straight from its database. First add the BlogCFC database as a datasource in the ColdFusion or Lucee Administrator, then type its name here. Importing again updates what came in before, including entries brought in with the older BlogCFC import.</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="blogCfcDsn">Datasource:</label></td>
		<td class="#blockClass#"><input type="text" id="blogCfcDsn" class="k-textbox" maxlength="100" placeholder="eg. blogcfc" style="width: 50%;"></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#">Optional: only when one BlogCFC database holds more than one blog. Type the blog's name as BlogCFC knows it (eg. Default).</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="blogCfcBlog">Blog:</label></td>
		<td class="#blockClass#"><input type="text" id="blogCfcBlog" class="k-textbox" maxlength="50" style="width: 50%;"></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#">Optional: the old blog's enclosures folder on this server, for the pictures attached to entries (eg. C:\inetpub\wwwroot\oldblog\enclosures). Copy it to this server first if the old blog is somewhere else.</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="blogCfcFolder">Pictures folder:</label></td>
		<td class="#blockClass#"><input type="text" id="blogCfcFolder" class="k-textbox" maxlength="400" style="width: 95%;"></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#"></td>
		<td class="#blockClass#">
			<button type="button" id="blogCfcRead" class="k-button k-primary sourceButton" title="Read the BlogCFC database to see what it holds; nothing is saved yet">Read BlogCFC</button>
			<span id="blogCfcStatus" class="k-form-hint"></span>
		</td>
	</tr>

</table>
	</div></div>
</li>
<li>
	Import from WordPress
	<div><div class="importPanel">
<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<tr><td colspan="2" class="#blockClass#">In WordPress, open Tools, Export, All content, and choose the .xml file it gives you here. <a href="https://galaxieblog.org/backup-import-and-export##wordpress" target="_blank" rel="noopener">Learn more</a></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">Pictures:</td>
		<td class="#blockClass#"><label><input type="checkbox" id="wordPressPictures" class="k-checkbox" checked> Copy the pictures from the old site to this blog</label></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><span class="k-form-hint">The old site has to be up while you import, so the pictures can be copied. Leave this unchecked to keep using them where they are.</span></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">Export file:</td>
		<td class="#blockClass#">
			<input type="file" id="wordPressFile" accept=".xml,text/xml,application/xml" style="display: none;">
			<button type="button" id="wordPressChoose" class="k-button k-primary sourceButton" title="Pick the WordPress export file (.xml); nothing is saved yet">Choose the WordPress file</button>
			<span id="wordPressStatus" class="k-form-hint"></span>
		</td>
	</tr>

</table>
	</div></div>
</li>
<li>
	Import from Wix
	<div><div class="importPanel">
<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<tr><td colspan="2" class="#blockClass#">Paste a Wix API key with Wix Blog read permission, and your site ID. The key isn't saved. <a href="https://galaxieblog.org/backup-import-and-export##wix" target="_blank" rel="noopener">How to get them</a></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="wixKey">API key:</label></td>
		<td class="#blockClass#"><textarea id="wixKey" class="k-textbox" rows="3" maxlength="5000" style="width: 95%; word-break: break-all;" autocomplete="off" spellcheck="false"></textarea></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="wixSite">Site ID:</label></td>
		<td class="#blockClass#"><input type="text" id="wixSite" class="k-textbox" maxlength="36" placeholder="eg. 1a2b3c4d-1a2b-1a2b-1a2b-1a2b3c4d5e6f" style="width: 50%;" autocomplete="off" spellcheck="false"></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">Pictures:</td>
		<td class="#blockClass#"><label><input type="checkbox" id="wixPictures" class="k-checkbox" checked> Copy the pictures from Wix to this blog</label></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#"></td>
		<td class="#blockClass#">
			<button type="button" id="wixRead" class="k-button k-primary sourceButton" title="Read your Wix posts to see what comes over; nothing is saved yet">Read Wix</button>
			<span id="wixStatus" class="k-form-hint"></span>
		</td>
	</tr>

	<!--- Import from a feed (2026-11-19, owner): any blog's RSS or Atom feed, mostly for filling test sites (importers/FeedImporter.cfc). --->
</table>
	</div></div>
</li>
<li>
	Import from a feed
	<div><div class="importPanel">
<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<tr><td colspan="2" class="#blockClass#">Paste any blog's RSS or Atom feed address. It brings posts, not comments or pages. <a href="https://galaxieblog.org/backup-import-and-export##rss" target="_blank" rel="noopener">Learn more</a></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right"><label for="feedUrl">Feed address:</label></td>
		<td class="#blockClass#"><input type="url" id="feedUrl" class="k-textbox" maxlength="2000" placeholder="eg. https://example.com/feed/" style="width: 95%;" autocomplete="off" spellcheck="false"></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">Older posts:</td>
		<td class="#blockClass#"><label><input type="checkbox" id="feedAllPages" class="k-checkbox" checked> Go back through older posts where the feed allows it (WordPress, Galaxie Blog, and Atom feeds with a next page)</label></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">Pictures:</td>
		<td class="#blockClass#"><label><input type="checkbox" id="feedPictures" class="k-checkbox" checked> Copy the pictures on that blog's site to this blog</label></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#"></td>
		<td class="#blockClass#">
			<button type="button" id="feedRead" class="k-button k-primary sourceButton" title="Read the posts in the feed; nothing is saved yet">Read the feed</button>
			<span id="feedStatus" class="k-form-hint"></span>
		</td>
	</tr>

</table>
	</div></div>
</li>
</ul>

<!--- The import window (2026-12-04, owner): opens once a package or a blog has been read; the same for every source. --->
<template id="packageWindowTemplate">
<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
<table align="center" class="#blockClass#" width="100%" cellpadding="2" cellspacing="0">
	<tr class="packagePreviewRow"><td colspan="2" class="#blockClass#"><blockquote class="k-notification-info"><p>Nothing has been saved yet. Importing again later updates what this brings in; it doesn't make copies. Posts keep their addresses, and a post whose author has no user here is put under your name.</p></blockquote></td></tr>
	<tr class="blockSpacer packagePreviewRow"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr class="packagePreviewRow">
		<td class="#blockClass#" align="right" style="width: 20%;">Found:</td>
		<td class="#blockClass#" id="packagePreview"></td>
	</tr>
	<cfif application.serverSupportsWebP>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer packagePreviewRow"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr class="packagePreviewRow"><td colspan="2" class="#blockClass#">WebP pictures are much smaller, so the pages load faster. The JPG and PNG pictures are kept for emails and sharing.<blockquote class="k-notification-warning"><p>Keep this window open while the copies are made.</p></blockquote></td></tr>
	<tr class="blockSpacer packagePreviewRow"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr class="packagePreviewRow">
		<td class="#blockClass#" align="right"><label for="packageWebp">WebP copies:</label></td>
		<td class="#blockClass#"><input type="checkbox" id="packageWebp" class="k-checkbox"> <label for="packageWebp">Make WebP copies of the pictures and show those on the pages</label></td>
	</tr>
	</cfif>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="packageDoneRow" style="display: none;"><td colspan="2" class="#blockClass#" id="packageDone"></td></tr>
	<tr class="blockSpacer packageProgressRow" style="display: none;"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr class="packageProgressRow" style="display: none;">
		<td class="#blockClass#" align="right" style="width: 20%;">Progress:</td>
		<td class="#blockClass#">
			<!--- A plain bar in the theme's highlight color (Kendo's progress bar isn't in the libraries the admin loads). --->
			<div style="width: 95%; height: 14px; border: 1px solid rgba(128,128,128,.5); border-radius: 7px; overflow: hidden;"><div id="packageProgress" class="k-state-selected" style="width: 0; height: 100%;"></div></div>
			<div id="packageProgressText"></div>
			<div>Please wait and keep this window open.</div>
		</td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#"></td>
		<td class="#blockClass#">
			<button type="button" id="packageImport" class="k-button k-primary" title="Save what was found to this blog; updates what came in before">Import</button>
			<button type="button" id="packageCancel" class="k-button">Cancel</button>
		</td>
	</tr>
</table>
</template>
</cfoutput>

<script>
	$(document).ready(function() {
		var proxy = "<cfoutput>#application.baseUrl#</cfoutput>/api/Settings.cfc";
		var token = "<cfoutput>#jsStringFormat(csrfToken)#</cfoutput>";
		var jobId = "";
		var importing = false;
		var imported = false;
		$("#importExportPanelBar").kendoPanelBar({ expandMode: "multiple" });

		function asObject(r) { if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = {}; } } return r || {}; }
		<!--- The Please wait window, while a file is uploaded or a blog is read. It closes before the next window opens. --->
		var waiting = false;
		function wait(message) {
			if (!waiting) {
				waiting = true;
				kendo.ui.ExtWaitDialog.show({ title: "Please wait...", message: "<span id='packageWait'></span>", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", icon: "k-ext-information" });
			}
			$("#packageWait").text(message);
		}
		function waitDone() {
			if (!waiting) { return; }
			waiting = false;
			kendo.ui.ExtWaitDialog.hide();
		}
		function problem(title, message) {
			waitDone();
			$.when(kendo.ui.ExtAlertDialog.show({ title: title, message: $("<div/>").text(message || "").html(), icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }));
		}
		function plural(n, one, many) { return n + " " + (n === 1 ? one : many); }
		function busy(on) { importing = on; if (!on) { waitDone(); } $(".sourceButton, #packageImport, #packageCancel").prop("disabled", on); }

		<!--- The download is a plain link; say it's being made, since a big blog takes a moment before the browser shows it.
		When the zip arrives, the server sends back the token as a cookie, and the button turns into a disabled "Download complete"
		(owner, 2026-12-09). Reopening this window gives a fresh button. If nothing arrives in 15 minutes, the button comes back. --->
		<!--- The progress bar (2026-12-19, owner): while the zip is made, the window asks the server how far it is every second
		(exportBlogPackageProgress) and moves the bar, with the step beside the button. Between the server's notes the bar creeps a
		little, so a long step (reading a big blog, making the zip) doesn't look stuck. --->
		$("#packageExportLink").on("click", function(e) {
			var link = $(this);
			if (link.hasClass("k-disabled")) { e.preventDefault(); return; }
			var downloadToken = String(Date.now()) + String(Math.floor(Math.random() * 1000000));
			var href = link.attr("href").replace(/&downloadToken=[^&]*/, "") + "&downloadToken=" + downloadToken;
			link.attr("href", href);
			link.addClass("k-disabled").attr("aria-disabled", "true");
			$("#packageExportStatus").text("Making your backup. Your browser will ask where to save it.");
			var shown = 0, server = 0, asking = false;
			function showProgress(pct) {
				shown = Math.max(shown, Math.min(100, pct));
				$("#packageExportProgress").css("width", shown + "%");
				$("#packageExportProgressBox").attr("aria-valuenow", Math.round(shown));
			}
			$("#packageExportProgress").css("width", 0);
			$("#packageExportProgressBox").show();
			showProgress(1);
			var started = Date.now();
			var timer = setInterval(function() {
				if (document.cookie.indexOf("galaxieBackupDone=" + downloadToken) !== -1) {
					clearInterval(timer);
					document.cookie = "galaxieBackupDone=; Path=/; Max-Age=0";
					showProgress(100);
					setTimeout(function() { $("#packageExportProgressBox").hide(); }, 1500);
					link.html('<i class="fas fa-check"></i>&nbsp; Download complete').attr("title", "The backup was downloaded. Open this window again to make another.");
					$("#packageExportStatus").text("Your browser has the file: look in its downloads.");
				} else if (Date.now() - started > 15 * 60 * 1000) {
					clearInterval(timer);
					$("#packageExportProgressBox").hide();
					link.removeClass("k-disabled").removeAttr("aria-disabled");
					$("#packageExportStatus").text("");
				} else {
					<!--- Creep toward the next step's start, never past it. --->
					var next = server < 20 ? 19 : server < 80 ? Math.min(80, server + 5) : server < 95 ? 94 : 99;
					if (shown < next) { showProgress(shown + (next - shown) * 0.05); }
					if (!asking) {
						asking = true;
						$.ajax({ type: "post", url: proxy + "?method=exportBlogPackageProgress", data: { csrfToken: token, downloadToken: downloadToken }, dataType: "json" })
							.done(function(r) {
								r = asObject(r);
								if (r && r.success && r.percent > 0) {
									server = r.percent;
									showProgress(server);
									if (r.label && document.cookie.indexOf("galaxieBackupDone=" + downloadToken) === -1) { $("#packageExportStatus").text(r.label + "..."); }
								}
							})
							.always(function() { asking = false; });
					}
				}
			}, 1000);
		});

		<!--- What a source holds, in its own window, with the Import button. --->
		function showPreview(r, statusSelector, label) {
			waitDone();
			jobId = r.jobId;
			var p = r.preview || {}, src = p.source || {};
			var lines = [];
			if (src.type === "galaxie") {
				lines.push((src.title ? "From " + src.title : "A package") + (p.created ? ", made " + new Date(p.created).toLocaleString([], { dateStyle: "long", timeStyle: "short" }) : "") + (p.galaxieVersion ? " with Galaxie Blog " + p.galaxieVersion : "") + ".");
			} else {
				lines.push("From " + ({ blogcfc: "BlogCFC", wordpress: "WordPress", wix: "Wix", feed: "a feed" }[src.type] || src.type) + (src.title ? ": " + src.title : "") + (src.url ? " (" + src.url + ")" : "") + ".");
			}
			var found = [plural(p.posts || 0, "post", "posts"), plural(p.pages || 0, "page", "pages"), plural(p.categories || 0, "category", "categories"), plural(p.tags || 0, "tag", "tags"), plural(p.comments || 0, "comment", "comments"), plural(p.pictures || 0, "picture", "pictures")];
			if (p.postsAlreadyHere) { lines.push(plural(p.postsAlreadyHere, "post or page is", "posts and pages are") + " already on this blog and will be updated."); }
			$("#packageStatus, #blogCfcStatus, #wordPressStatus, #wixStatus, #feedStatus").text("");
			$(statusSelector).text(label);
			imported = false;
			$("#packageWindow").closest(".k-window").remove();
			var box = $('<div id="packageWindow"></div>').html($("#packageWindowTemplate").html()).appendTo(document.body);
			$.each(lines, function(i, line) { $("#packagePreview").append($("<div/>").text(line)); });
			var list = $('<ul style="list-style: disc; margin: 6px 0; padding-left: 24px;"></ul>');
			$.each(found, function(i, text) { list.append($('<li style="list-style: disc;"></li>').text(text)); });
			$("#packagePreview > div").first().after(list);
			$("#packageImport").on("click", function() {
				if (!jobId) { return; }
				busy(true);
				$(".packageProgressRow").show();
				step();
			});
			$("#packageCancel").on("click", function() { box.data("kendoWindow").close(); });
			box.kendoWindow({
				title: "Import",
				modal: true,
				resizable: false,
				actions: ["Close"],
				width: Math.min(760, $(window).width() - 30),
				<!--- Not while it's saving; closing before that forgets what was read. --->
				close: function(e) {
					if (importing) { e.preventDefault(); return; }
					discard();
					$(statusSelector).text("");
					<!--- Done: nothing left to do in the window behind it either. --->
					if (imported) { $("#importExportPanelBar").closest(".k-window-content").data("kendoWindow").close(); }
				},
				deactivate: function() { this.destroy(); }
			}).data("kendoWindow").center().open();
		}

		<!--- Sends a file in pieces of 4 MB, then gives done() its id: a server may refuse a big upload (IIS over 30 MB). A piece that
		doesn't arrive is tried again. --->
		function sendFile(file, statusSelector, done) {
			var id = "", size = 4 * 1024 * 1024, tries = 0;
			$.each(window.crypto.getRandomValues(new Uint8Array(16)), function(i, n) { id += ("0" + n.toString(16)).slice(-2); });
			function failed(message) {
				busy(false);
				$(statusSelector).text("");
				problem("The file could not be uploaded", message || "The server could not be reached.");
			}
			function next(offset) {
				wait("Uploading your file: " + Math.floor(offset * 100 / file.size) + "%");
				var data = new FormData();
				data.append("csrfToken", token);
				data.append("uploadId", id);
				data.append("offset", offset);
				data.append("part", file.slice(offset, offset + size), "part.zip");
				$.ajax({ type: "post", url: proxy + "?method=uploadImportPart", data: data, processData: false, contentType: false, dataType: "json" })
					.done(function(r) {
						r = asObject(r);
						if (!r.success) { failed(r.errorMessage); return; }
						r.size = Number(r.size); <!--- ColdFusion can send it as text --->
						if (r.size <= offset && ++tries > 3) { failed(); return; }
						if (r.size > offset) { tries = 0; }
						if (r.size >= file.size) { wait("Reading your file. This can take a minute or more."); done(id); } else { next(r.size); }
					})
					.fail(function(jqXHR, textStatus, error) {
						if (jqXHR.status === 403) { busy(false); $(statusSelector).text(""); createLoginWindow(); }
						else if (++tries > 3) { failed(error); }
						else { setTimeout(function() { next(offset); }, 2000 * tries); }
					});
			}
			if (!file.size) { failed("This file is empty."); return; }
			busy(true);
			next(0);
		}

		<!--- A package file --->
		$("#packageChoose").on("click", function() { $("#packageFile").click(); });
		$("#packageFile").on("change", function() {
			var file = this.files[0];
			this.value = "";
			if (!file) { return; }
			discard();
			if (!/\.zip$/i.test(file.name)) { problem("This package can't be imported", "Please choose the .zip file of a Galaxie Blog package."); return; }
			sendFile(file, "#packageStatus", function(uploadId) {
				$.ajax({ type: "post", url: proxy + "?method=openBlogPackage", data: { csrfToken: token, uploadId: uploadId }, dataType: "json" })
					.done(function(r) {
						r = asObject(r);
						if (!r.success) { $("#packageStatus").text(""); problem("This package can't be imported", r.errorMessage); return; }
						showPreview(r, "#packageStatus", file.name);
					})
					.fail(function(jqXHR, textStatus, error) {
						$("#packageStatus").text("");
						if (jqXHR.status === 403) { createLoginWindow(); } else { problem("The package could not be read", error || "The server could not be reached."); }
					})
					.always(function() { busy(false); });
			});
		});

		<!--- WordPress, from its export file --->
		$("#wordPressChoose").on("click", function() { $("#wordPressFile").click(); });
		$("#wordPressFile").on("change", function() {
			var file = this.files[0];
			this.value = "";
			if (!file) { return; }
			discard();
			if (!/\.xml$/i.test(file.name)) { problem("This file can't be imported", "Please choose the .xml file WordPress made (Tools > Export > All content)."); return; }
			sendFile(file, "#wordPressStatus", function(uploadId) {
				$.ajax({ type: "post", url: proxy + "?method=readWordPress", data: { csrfToken: token, uploadId: uploadId, downloadPictures: $("#wordPressPictures").is(":checked") ? "true" : "false" }, dataType: "json" })
					.done(function(r) {
						r = asObject(r);
						if (!r.success) { $("#wordPressStatus").text(""); problem("This file can't be imported", r.errorMessage); return; }
						showPreview(r, "#wordPressStatus", file.name);
					})
					.fail(function(jqXHR, textStatus, error) {
						$("#wordPressStatus").text("");
						if (jqXHR.status === 403) { createLoginWindow(); } else { problem("The file could not be read", error || "The server could not be reached."); }
					})
					.always(function() { busy(false); });
			});
		});

		<!--- A blog's RSS or Atom feed (2026-11-19) --->
		$("#feedRead").on("click", function() {
			var address = $.trim($("#feedUrl").val());
			if (!/^https?:\/\/\S+/i.test(address)) { problem("The feed's address", "Paste the feed's whole address, starting with https://. For example https://example.com/feed/."); return; }
			discard();
			wait($("#feedAllPages").is(":checked") ? "Reading the feed and its older pages. This can take a few minutes." : "Reading the feed.");
			busy(true);
			$.ajax({ type: "post", url: proxy + "?method=readFeed", dataType: "json", timeout: 600000,
				data: { csrfToken: token, feedUrl: address, downloadPictures: $("#feedPictures").is(":checked") ? "true" : "false", allPages: $("#feedAllPages").is(":checked") ? "true" : "false" } })
				.done(function(r) {
					r = asObject(r);
					if (!r.success) { $("#feedStatus").text(""); problem("The feed can't be imported", r.errorMessage); return; }
					showPreview(r, "#feedStatus", "Read.");
				})
				.fail(function(jqXHR, textStatus, error) {
					$("#feedStatus").text("");
					if (jqXHR.status === 403) { createLoginWindow(); } else { problem("The feed could not be read", error || "The server could not be reached."); }
				})
				.always(function() { busy(false); });
		});

		<!--- Wix, through its API with the site owner's key --->
		$("#wixRead").on("click", function() {
			var key = $.trim($("#wixKey").val()), site = $.trim($("#wixSite").val());
			if (!key || !site) { problem("The key and the site ID", "Paste the API key you made in Wix's API Keys Manager, and your site ID from your Wix dashboard's address."); return; }
			discard();
			wait("Reading your Wix blog. This can take a few minutes.");
			busy(true);
			$.ajax({ type: "post", url: proxy + "?method=readWix", dataType: "json",
				data: { csrfToken: token, apiKey: key, siteId: site, downloadPictures: $("#wixPictures").is(":checked") ? "true" : "false" } })
				.done(function(r) {
					r = asObject(r);
					if (!r.success) { $("#wixStatus").text(""); problem("Wix can't be imported", r.errorMessage); return; }
					<!--- The key isn't needed again: clear it from the page. --->
					$("#wixKey").val("");
					showPreview(r, "#wixStatus", "Read.");
				})
				.fail(function(jqXHR, textStatus, error) {
					$("#wixStatus").text("");
					if (jqXHR.status === 403) { createLoginWindow(); } else { problem("Wix could not be read", error || "The server could not be reached."); }
				})
				.always(function() { busy(false); });
		});

		<!--- BlogCFC, from its datasource --->
		$("#blogCfcRead").on("click", function() {
			var dsn = $.trim($("#blogCfcDsn").val());
			if (!dsn) { problem("Which datasource?", "Type the name of the BlogCFC database's datasource, as it is in the ColdFusion or Lucee Administrator."); return; }
			discard();
			wait("Reading your BlogCFC blog. This can take a minute or more.");
			busy(true);
			$.ajax({ type: "post", url: proxy + "?method=readBlogCfc", dataType: "json",
				data: { csrfToken: token, dsn: dsn, blogName: $.trim($("#blogCfcBlog").val()), enclosureFolder: $.trim($("#blogCfcFolder").val()) } })
				.done(function(r) {
					r = asObject(r);
					if (!r.success) { $("#blogCfcStatus").text(""); problem("BlogCFC can't be imported", r.errorMessage); return; }
					showPreview(r, "#blogCfcStatus", "Read.");
				})
				.fail(function(jqXHR, textStatus, error) {
					$("#blogCfcStatus").text("");
					if (jqXHR.status === 403) { createLoginWindow(); } else { problem("BlogCFC could not be read", error || "The server could not be reached."); }
				})
				.always(function() { busy(false); });
		});

		<!--- One batch at a time until it's finished; the server keeps its place, so Import carries on after a problem. --->
		function step(webpDone) {
			$.ajax({ type: "post", url: proxy + "?method=importBlogPackageStep", data: { csrfToken: token, jobId: jobId, makeWebp: $("#packageWebp").is(":checked"), webpDone: webpDone === true }, dataType: "json" })
				.done(function(r) {
					r = asObject(r);
					if (!r.success) {
						busy(false);
						problem("The import stopped", r.errorMessage);
						return;
					}
					$("#packageProgress").css("width", (r.percent || 0) + "%");
					$("#packageProgressText").text(r.finished ? "" : r.stepLabel + "...");
					if (r.finished) { finished(r); } else if (r.pictures) { makeWebp(r.pictures, 0); } else { step(); }
				})
				.fail(function(jqXHR, textStatus, error) {
					busy(false);
					if (jqXHR.status === 403) { createLoginWindow(); } else { problem("The import stopped", (error || "The server could not be reached.") + " Press Import to carry on from where it stopped."); }
				});
		}

		<!--- The pictures are in and the posts aren't yet: the browser makes the WebP copies (galaxiePictures.js), since not every server
		can. A picture that can't be read, or isn't smaller as a WebP, stays as it is. --->
		function makeWebp(pictures, i) {
			if (i >= pictures.length) { step(true); return; }
			$("#packageProgressText").text("Making WebP copies: " + (i + 1) + " of " + pictures.length);
			fetch(pictures[i].url, { credentials: "same-origin" })
				.then(function(r) { if (!r.ok) { throw new Error(); } return r.blob(); })
				.then(function(blob) { return galaxiePictures.prepare(blob, { name: pictures[i].rel.split("/").pop(), original: true }); })
				.then(function(made) {
					if (!made.webp && !made.makeWebp) { return; }
					var data = new FormData();
					data.append("csrfToken", token);
					data.append("jobId", jobId);
					data.append("rel", pictures[i].rel);
					data.append("hero", pictures[i].hero ? "true" : "false");
					if (made.webp) { data.append("webpCopy", made.webp, "copy.webp"); }
					return fetch(proxy + "?method=saveImportWebp", { method: "POST", body: data, credentials: "same-origin" });
				})
				.catch(function() {})
				.then(function() { makeWebp(pictures, i + 1); });
		}

		function finished(r) {
			var c = r.counts || {};
			function bullets(items) {
				var list = $('<ul style="list-style: disc; margin: 6px 0 12px; padding-left: 24px; max-height: 30vh; overflow-y: auto;"></ul>');
				$.each(items, function(i, text) { list.append($('<li style="list-style: disc;"></li>').text(text)); });
				return list;
			}
			var box = $("#packageDone").empty().append('<blockquote class="k-notification-info"><p><b>Success! The import is done.</b> Your posts are on the blog now.</p></blockquote>');
			box.append("<div>Imported:</div>", bullets([plural(c.posts || 0, "post or page", "posts and pages"), plural(c.categories || 0, "category", "categories"), plural(c.tags || 0, "tag", "tags"), plural(c.comments || 0, "comment", "comments")]));
			if ((r.notes || []).length) { box.append("<div>Good to know:</div>", bullets(r.notes)); }
			$(".packagePreviewRow, .packageProgressRow").hide();
			$(".packageDoneRow").show();
			$("#packageImport").hide();
			imported = true;
			$("#packageCancel").text("Close");
			$("#packageWindow").data("kendoWindow").center();
			busy(false);
			jobId = "";
			if (typeof galaxieSaved === "function") { galaxieSaved("The import is done."); }
		}

		function discard() {
			if (!jobId) { return; }
			$.ajax({ type: "post", url: proxy + "?method=discardBlogPackage", data: { csrfToken: token, jobId: jobId }, dataType: "json" });
			jobId = "";
		}
	});
</script>
