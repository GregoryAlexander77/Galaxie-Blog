<!doctype html>
<cfsilent>
<!--- Publishing and taking off the site need Release Posts, or an Author's own post (2026-12-16). --->
<cfset gridRights = application.blog.users.sessionPostRights()>
<!--- Kendo Grid version of ../jsGrid/posts.cfm. Note: the previous draft of this file was actually a
	stale, mislabeled copy of the comments grid (it called getCommentsForGrid, referenced an
	undefined "postsGrid" variable and an undefined "commentType" var) -- it never worked and has
	been replaced here with a real posts grid built against getPostsForGrid / updatePostViaKendoGrid
	(released checkbox, batch saved) / removePostViaKendoGrid (delete). Also reused for the Pages
	grid via cfcase 57 in adminInterface.cfm, same as the jsGrid version, by way of the showPages/
	showBlogPosts args. --->
<cfscript>
	gridName = "postsGrid";
	param name="showPages" default="false";
	param name="showBlogPosts" default="true";
</cfscript>
</cfsilent>
<html>
<head><cfoutput>
	<script type="text/javascript" src="#application.baseUrl#/assets/libs/dayjs/dayjs.min.js"></script>
	</cfoutput>
	<p><cfif not session.isMobile>All columns are sortable and searchable/filterable. Blog Posts have a date and are placed on the main blog page.<cfif gridRights.release> To release a blog post, check the Released checkbox and click Save on the toolbar.<cfelse> Your role can change a blog post but not publish it.</cfif></cfif> Click on a post's title or body to view its details.<cfif gridRights.release> Delete here takes a post off your site; to show it again, open it and uncheck Remove.</cfif><cfif application.blog.users.windowOpens(131)> A post deleted for good from its details can be brought back for 30 days from <a href="javascript:createAdminInterfaceWindow(131);">Deleted posts and pages</a>.</cfif></p>
<cfif gridRights.create><button id="newPostBtn" class="k-button k-primary" type="button" onclick="createAdminInterfaceWindow(24,'newPost');">Create New Post</button></cfif>
</head>

<body>

<div id="<cfoutput>#gridName#</cfoutput>"></div>

<script>
	// The Post column shows a plain-text preview of the post. It used to show the first 125 characters of the raw HTML,
	// unencoded: when that cut landed inside a tag, the broken markup swallowed the next cell and every column after it
	// in that row moved one place left (dates under Post, views under Posted...). DOMParser reads the HTML without
	// running scripts or loading images.
	function postBodyPreview(body) {
		if (!body) { return ""; }
		var text = new DOMParser().parseFromString(removeStrBetween(body, "postData").replace(/</g, " <"), "text/html").body.textContent || "";
		return truncateWithEllipses(text.replace(/\s+/g, " ").trim(), 125);
	}
</script>
<script type="text/x-kendo-template" id="titleTemplate">
	<a href="javascript:createAdminInterfaceWindow(6, #: PostId #);">#: Title #</a># if (data.ReadAccess) { # <i class="fas fa-lock galaxieGridLock" title="#: data.ReadAccess === 'members' ? 'Only signed-in members can read this' : 'Only members in some groups can read this' #" aria-label="#: data.ReadAccess === 'members' ? 'Only signed-in members can read this' : 'Only members in some groups can read this' #"></i># } #
</script>
<cfif not session.isMobile>
<cfsilent><!--- The preview is plain text (see postBodyPreview above), so it is encoded with #: #. ---></cfsilent>
<script type="text/x-kendo-template" id="bodyTemplate">
	<a href="javascript:createAdminInterfaceWindow(6, #: PostId #);">#: postBodyPreview(Body) #</a>
</script>
</cfif>

<!--- Delete asks, then deletes at once (2026-10-24). --->
<cfinclude template="deleteCommand.cfm">
<script>
	$(document).ready(function() {

		postsDs = new kendo.data.DataSource({
			transport: {
				read: {
					url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=getPostsForGrid&gridType=kendo&showPages=<cfoutput>#showPages#</cfoutput>&showBlogPosts=<cfoutput>#showBlogPosts#</cfoutput>&csrfToken=<cfoutput>#csrfToken#</cfoutput>",
					dataType: "json",
					method: "post"
				},
				update: {
					url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=updatePostViaKendoGrid&csrfToken=<cfoutput>#csrfToken#</cfoutput>",
					dataType: "json",
					method: "post"
				},
				destroy: {
					url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=removePostViaKendoGrid&csrfToken=<cfoutput>#csrfToken#</cfoutput>",
					dataType: "json",
					method: "post"
				},
				parameterMap: function(options, operation) {
					if (operation !== "read" && options.models) {
						return { models: kendo.stringify(options.models) };
					}
				}
			},
			cache: false,
			batch: true,
			pageSize: <cfif session.isMobile>7<cfelse>15</cfif>,
			schema: {
				<!--- Not released: a [CHECK: ...] note is still in it (2026-12-21). Kendo raises its error event for this answer. --->
				errors: function(response) { return response && response.errorMessage; },
				model: {
					id: "PostId",
					fields: {
						PostId: { type: "number", editable: false, nullable: false },
						FullName: { type: "string", editable: false, nullable: true },
						Title: { type: "string", editable: false, nullable: false },
						Body: { type: "string", editable: false, nullable: true },
						BlogSortDate: { type: "string", editable: false, nullable: true },
						DatePosted: { type: "string", editable: false, nullable: true },
						Reads30: { type: "number", editable: false, nullable: true },
						Released: { type: "boolean", editable: true, nullable: false }
					}
				}
			}
		});

		<!--- Response from updatePostViaKendoGrid may ask us to prompt for emailing subscribers, same as the jsGrid version. --->
		postsDs.bind("requestEnd", function(e) {
			if (e.type === "update" && e.response && e.response.promptToEmailSubscriber && e.response.testSite) {
				<!--- A test site: the email goes only to the blog's own address, and the question says so (2026-12-23). --->
				var testPostId = e.response.postId;
				galaxieAskTestEmail(function (send) { if (send && testPostId) { sendEmailToSubscribers(testPostId); } });
			} else if (e.type === "update" && e.response && e.response.promptToEmailSubscriber) {
				var savedPostId = e.response.postId;
				$.when(kendo.ui.ExtYesNoDialog.show({
					title: "Email Post?",
					message: "Do you want to email this post to the subscribers?",
					icon: "k-ext-question",
					width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>",
					height: "215px"
				})).done(function(response) {
					if (response['button'] == 'Yes' && savedPostId) {
						sendEmailToSubscribers(savedPostId);
					}
				});
			} else if (e.type === "update" && e.response && e.response.emailSent) {
				<!--- Blog Options, Subscriber Email is set to send automatically: the server already emailed it. --->
				kendo.ui.ExtAlertDialog.show({ title: "Post Emailed", message: e.response.testSite ? "This is a test site, so a test copy was emailed only to the blog's own address. Your subscribers weren't emailed." : "This post was emailed to the subscribers.", icon: "k-ext-information", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" });
			}
		});

		postsDs.bind("error", function(e) {
			if (e.errors) {
				postsDs.cancelChanges();
				kendo.ui.ExtAlertDialog.show({ title: "Not published", message: e.errors, icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" });
			}
		});

		galaxieGridKeepRow(postsDs);
		$("#<cfoutput>#gridName#</cfoutput>").kendoGrid({
			dataSource: postsDs,
			editable: <cfoutput>#gridRights.release ? "true" : "false"#</cfoutput>,
			<cfif gridRights.release>toolbar: ["save", "cancel"],</cfif>
			excel: {
				fileName: "posts.xlsx",
				filterable: true,
				allPages: true
			},
			<cfif session.isMobile>mobile: true,</cfif>
			height: 725,
			navigatable: true,
			filterable: true,
			sortable: { mode: "multiple", allowUnsort: true, showIndexes: true },
			pageable: { pageSizes: [10,20,50,100,"All"], refresh: true },
			groupable: true,
			selectable: "<cfif session.isMobile>cell<cfelse>multiple cell</cfif>",
			allowCopy: true,
			reorderable: true,
			resizable: true,
			columnMenu: true,
			columns: [{
				field: "PostId",
				title: "I.D.",
				hidden: true,
				filterable: false
			}, {
				field: "FullName",
				title: "Author",
				filterable: true,
				width: "<cfif session.isMobile>25<cfelse>10</cfif>%"
			}, {
				field: "Title",
				title: "Title",
				filterable: true,
				width: "<cfif session.isMobile>45<cfelse>21</cfif>%",
				template: kendo.template($("#titleTemplate").html())
			<cfif not session.isMobile>}, {
				field: "Body",
				title: "Post",
				filterable: true,
				width: "<cfif session.isMobile>28<cfelse>20</cfif>%",
				template: kendo.template($("#bodyTemplate").html())
			}, {
				field: "BlogSortDate",
				title: "Sort Date",
				filterable: true,
				width: "<cfif session.isMobile>8<cfelse>14</cfif>%",
				template: "#= BlogSortDate ? dayjs(BlogSortDate).format('MM/DD/YYYY h:mm A') : '' #"
			}, {
				field: "DatePosted",
				title: "Posted",
				filterable: true,
				width: "<cfif session.isMobile>8<cfelse>14</cfif>%",
				template: "#= DatePosted ? dayjs(DatePosted).format('MM/DD/YYYY h:mm A') : '' #"
			}, {
				<!--- People's reads in the last 30 days (2026-10-24); it was lifetime views a month, bots included. --->
				field: "Reads30",
				title: "Reads (30 days)",
				filterable: true,
				width: "<cfif session.isMobile>7<cfelse>8</cfif>%"</cfif>
			}, {
				field: "Released",
				<cfif session.isMobile>headerTemplate: '<i class="fas fa-thumbs-up"></i>',<cfelse>title: "Released",</cfif>
				filterable: true,
				width: "<cfif session.isMobile>15<cfelse>7</cfif>%"
			}, {
				command: [$.extend(galaxieGridDeleteCommand("post", ["Title"], "It is taken off your site. To show it again, open it and uncheck Remove."), { attr: 'title="Take this post off your site"' })],
				hidden: <cfoutput>#gridRights.release ? "false" : "true"#</cfoutput>,
				title: "&nbsp;",
				width: "<cfif session.isMobile>15<cfelse>7</cfif>%"
			}]
		});

	});//document ready

	function sendEmailToSubscribers(postId) {
		$.ajax({
			type: 'post',
			url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Comments.cfc?method=sendPostEmailToSubscribers",
			dataType: "json",
			data: {
				csrfToken: "<cfoutput>#csrfToken#</cfoutput>",
				postId: postId
			}
		}).fail(function(jqXHR, textStatus, error) {
			if (jqXHR.status === 403) {
				createLoginWindow();
			} else {
				$.when(kendo.ui.ExtAlertDialog.show({ title: "Error while consuming the sendPostEmailToSubscribers function", message: error, icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })
					).done(function() {});
			}
		});
	}
</script>

</body>
</html>
