<!--- Import and Export (window 41, 2026-11-17, owner): back up the blog's content as a Galaxie Blog package (a .zip), and import a
package - a backup, a blog moved from another server, or (next) one made from WordPress, BlogCFC or another blog. The work is in
common/cfc/BlogPackage.cfc; ProxyController.cfc exportBlogPackage, openBlogPackage, importBlogPackageStep, discardBlogPackage.
Replaces the BlogCFC-only window; that one is still window 129 until the new BlogCFC import is here. --->
<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
<cfset exportUrl = application.baseUrl & "/common/cfc/ProxyController.cfc?method=exportBlogPackage&csrfToken=" & encodeForUrl(csrfToken)>
<cfoutput>
<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Back up your blog</h4></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#">Downloads your posts, pages, categories, tags and comments, with the pictures they use, as one .zip file. Keep it somewhere safe, or import it below on another Galaxie Blog to move your blog to a new server or database. It can take a minute on a big blog.</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">Backup:</td>
		<td class="#blockClass#">
			<a id="packageExportLink" class="k-button k-primary" href="#exportUrl#" download><i class="fas fa-file-archive"></i>&nbsp; Download a backup</a>
			<span id="packageExportStatus" class="k-form-hint"></span>
		</td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><span class="k-form-hint">Not in the backup yet: your settings, themes, menus, scenes, forms, users' passwords, members, bookings and the shop. Make a database backup too, as you do now.</span></td></tr>

	<tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Import</h4></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#">Choose a Galaxie Blog package (.zip): a backup from above, or one from another Galaxie Blog. You'll see what's in it before anything is saved. Importing the same package again updates what it brought in the first time; it doesn't make copies. Posts keep their addresses, and a post whose author has no user here is put under your name.</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">Package:</td>
		<td class="#blockClass#">
			<input type="file" id="packageFile" accept=".zip,application/zip" style="display: none;">
			<button type="button" id="packageChoose" class="k-button k-primary">Choose a package</button>
			<span id="packageStatus" class="k-form-hint"></span>
		</td>
	</tr>
	<tr class="blockSpacer packagePreviewRow" style="display: none;"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr class="packagePreviewRow" style="display: none;">
		<td class="#blockClass#" align="right">In it:</td>
		<td class="#blockClass#" id="packagePreview"></td>
	</tr>
	<tr class="blockSpacer packagePreviewRow" style="display: none;"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr class="packagePreviewRow" style="display: none;">
		<td class="#blockClass#"></td>
		<td class="#blockClass#">
			<button type="button" id="packageImport" class="k-button k-primary">Import</button>
			<button type="button" id="packageCancel" class="k-button">Cancel</button>
		</td>
	</tr>
	<tr class="blockSpacer packageProgressRow" style="display: none;"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr class="packageProgressRow" style="display: none;">
		<td class="#blockClass#" align="right">Progress:</td>
		<td class="#blockClass#">
			<!--- A plain bar in the theme's highlight color (Kendo's progress bar isn't in the libraries the admin loads). --->
			<div style="width: 95%; height: 14px; border: 1px solid rgba(128,128,128,.5); border-radius: 7px; overflow: hidden;"><div id="packageProgress" class="k-state-selected" style="width: 0; height: 100%;"></div></div>
			<div id="packageProgressText" class="k-form-hint"></div>
		</td>
	</tr>

	<tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Other blog software</h4></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#">Importing from WordPress and BlogCFC is coming to this window, using the same package. Until then, the <a href="javascript:createAdminInterfaceWindow(129);">older BlogCFC import</a> still works.</td></tr>
</table>
</cfoutput>

<script>
	$(document).ready(function() {
		var proxy = "<cfoutput>#application.baseUrl#</cfoutput>/common/cfc/ProxyController.cfc";
		var token = "<cfoutput>#jsStringFormat(csrfToken)#</cfoutput>";
		var jobId = "";

		function asObject(r) { if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = {}; } } return r || {}; }
		function problem(title, message) {
			$.when(kendo.ui.ExtAlertDialog.show({ title: title, message: $("<div/>").text(message || "").html(), icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }));
		}
		function plural(n, one, many) { return n + " " + (n === 1 ? one : many); }

		<!--- The download is a plain link; say it's being made, since a big blog takes a moment before the browser shows it. --->
		$("#packageExportLink").on("click", function() {
			$("#packageExportStatus").text("Making your backup. Your browser will ask where to save it.");
			setTimeout(function() { $("#packageExportStatus").text(""); }, 20000);
		});

		$("#packageChoose").on("click", function() { $("#packageFile").click(); });
		$("#packageFile").on("change", function() {
			var file = this.files[0];
			this.value = "";
			if (!file) { return; }
			discard();
			$(".packagePreviewRow, .packageProgressRow").hide();
			var data = new FormData();
			data.append("csrfToken", token);
			data.append("package", file);
			$("#packageStatus").text("Reading " + file.name + "...");
			$("#packageChoose").prop("disabled", true);
			$.ajax({ type: "post", url: proxy + "?method=openBlogPackage", data: data, processData: false, contentType: false, dataType: "json" })
				.done(function(r) {
					r = asObject(r);
					if (!r.success) { $("#packageStatus").text(""); problem("This package can't be imported", r.errorMessage); return; }
					jobId = r.jobId;
					var p = r.preview || {}, src = p.source || {};
					var lines = [];
					lines.push((src.title ? "From " + src.title : "A package") + (p.created ? ", made " + new Date(p.created).toLocaleString([], { dateStyle: "long", timeStyle: "short" }) : "") + (p.galaxieVersion ? " with Galaxie Blog " + p.galaxieVersion : "") + ".");
					lines.push(plural(p.posts || 0, "post", "posts") + ", " + plural(p.pages || 0, "page", "pages") + ", " + plural(p.categories || 0, "category", "categories") + ", " + plural(p.tags || 0, "tag", "tags") + ", " + plural(p.comments || 0, "comment", "comments") + " and " + plural(p.pictures || 0, "picture", "pictures") + ".");
					if (p.postsAlreadyHere) { lines.push(plural(p.postsAlreadyHere, "post or page is", "posts and pages are") + " already on this blog and will be updated from the package."); }
					$("#packagePreview").empty();
					$.each(lines, function(i, line) { $("#packagePreview").append($("<div/>").text(line)); });
					$("#packageStatus").text(file.name);
					$(".packagePreviewRow").show();
				})
				.fail(function(jqXHR, textStatus, error) {
					$("#packageStatus").text("");
					if (jqXHR.status === 403) { createLoginWindow(); } else { problem("The package could not be uploaded", error || "The server could not be reached. A very large file may be over the server's upload limit."); }
				})
				.always(function() { $("#packageChoose").prop("disabled", false); });
		});

		$("#packageCancel").on("click", function() {
			discard();
			$(".packagePreviewRow").hide();
			$("#packageStatus").text("");
		});

		$("#packageImport").on("click", function() {
			if (!jobId) { return; }
			$("#packageImport, #packageCancel, #packageChoose").prop("disabled", true);
			$(".packageProgressRow").show();
			step();
		});

		<!--- One batch at a time until it's finished; the server keeps its place, so Import carries on after a problem. --->
		function step() {
			$.ajax({ type: "post", url: proxy + "?method=importBlogPackageStep", data: { csrfToken: token, jobId: jobId }, dataType: "json" })
				.done(function(r) {
					r = asObject(r);
					if (!r.success) {
						$("#packageImport, #packageCancel, #packageChoose").prop("disabled", false);
						problem("The import stopped", r.errorMessage);
						return;
					}
					$("#packageProgress").css("width", (r.percent || 0) + "%");
					$("#packageProgressText").text(r.finished ? "" : r.stepLabel + "...");
					if (r.finished) { finished(r); } else { step(); }
				})
				.fail(function(jqXHR, textStatus, error) {
					$("#packageImport, #packageCancel, #packageChoose").prop("disabled", false);
					if (jqXHR.status === 403) { createLoginWindow(); } else { problem("The import stopped", (error || "The server could not be reached.") + " Press Import to carry on from where it stopped."); }
				});
		}

		function finished(r) {
			var c = r.counts || {};
			var text = "Imported " + plural(c.posts || 0, "post or page", "posts and pages") + ", " + plural(c.categories || 0, "category", "categories") + ", " + plural(c.tags || 0, "tag", "tags") + " and " + plural(c.comments || 0, "comment", "comments") + ".";
			$("#packageProgressText").empty().append($("<div/>").text(text));
			$.each(r.notes || [], function(i, n) { $("#packageProgressText").append($("<div/>").text(n)); });
			$(".packagePreviewRow").hide();
			$("#packageStatus").text("");
			$("#packageChoose").prop("disabled", false);
			$("#packageImport, #packageCancel").prop("disabled", false);
			jobId = "";
			if (typeof galaxieSaved === "function") { galaxieSaved("The package was imported."); }
		}

		function discard() {
			if (!jobId) { return; }
			$.ajax({ type: "post", url: proxy + "?method=discardBlogPackage", data: { csrfToken: token, jobId: jobId }, dataType: "json" });
			jobId = "";
		}
	});
</script>
