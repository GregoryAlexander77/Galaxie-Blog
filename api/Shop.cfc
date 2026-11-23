<cfcomponent displayName="Shop" extends="ApiBase" output="false" hint="The shop: settings, products, the cart and checkout, orders and refunds. Called by the browser (2026-11-22, split out of ProxyController.cfc).">


	<cffunction name="saveShopSettings" access="remote" returnformat="json" output="false" hint="The shop's switches, from the Shop window.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="enabled" default="false" required="false">
		<cfargument name="promotionCodes" default="false" required="false">
		<cfargument name="downloadDays" default="7" required="false">
		<cfargument name="downloadLimit" default="5" required="false">
		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn()>
			<cfset application.shop.saveSettings(isBoolean(arguments.enabled) and arguments.enabled, isBoolean(arguments.promotionCodes) and arguments.promotionCodes, arguments.downloadDays, arguments.downloadLimit)>
			<cfset response[ "success" ] = true>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="saveShopLabels" access="remote" returnformat="json" output="false" hint="The shop's labels, from the Shop window's Labels section (2026-10-22).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="labelsJson" type="string" default="{}" required="false" hint="JSON: { key: text }.">
		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfset var labels = isJSON(arguments.labelsJson) ? deserializeJSON(arguments.labelsJson) : "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn()>
			<cfif isStruct(labels)>
				<cfset application.shop.saveLabels(labels)>
				<cfset response[ "success" ] = true>
			<cfelse>
				<cfset response[ "errorMessage" ] = "The labels could not be read.">
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="saveShopProduct" access="remote" returnformat="json" output="false" hint="Adds or changes a product (window 112).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="productJson" type="string" default="{}" required="false" hint="JSON: productId, name, description, imageUrl, kind, price, shippingPrice, trackStock, stock, active.">
		<cfset var response = { "success": false, "errorMessage": "", "productId": 0 }>
		<cfset var saved = "">
		<cfset var key = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn()>
			<cfif not isJSON(arguments.productJson) or not isStruct(deserializeJSON(arguments.productJson))>
				<cfset response[ "errorMessage" ] = "The product couldn't be read. Please try again.">
			<cfelse>
				<cfset saved = application.shop.saveProduct(deserializeJSON(arguments.productJson))>
				<cfset response[ "success" ] = saved.success>
				<cfset response[ "productId" ] = saved.productId>
				<cfloop collection="#saved.errors#" item="key">
					<cfset response[ "errorMessage" ] = listAppend(response.errorMessage, saved.errors[key], chr(10))>
				</cfloop>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="deleteShopProduct" access="remote" returnformat="json" output="false" hint="Deletes a product, or switches it off when it has orders.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="productId" default="0" required="false">
		<cfset var response = { "success": false, "errorMessage": "", "message": "" }>
		<cfset var result = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.productId)>
			<cfset result = application.shop.deleteProduct(val(arguments.productId))>
			<cfset response[ "success" ] = result.success>
			<cfset response[ "message" ] = result.message>
			<cfif not result.success><cfset response[ "errorMessage" ] = result.message></cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="uploadShopProductImage" access="remote" returnformat="json" output="false" hint="A product's picture (window 112), or a booking type's (window 91, folder=bookings). Returns url.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="folder" type="string" required="false" default="shop" hint="shop or bookings (2026-10-22).">
		<!--- The uploaded file's form field. Declared so strict argument checking accepts it; cffile reads it from the form. --->
		<cfargument name="file" required="false" default="">
		<cfset var response = { "success": false, "errorMessage": "", "url": "" }>
		<cfset var uploaded = "">
		<cfset var saved = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cffile action="upload" fileField="file" destination="#getTempDirectory()#" nameConflict="makeUnique" result="uploaded">
				<cfif uploaded.fileSize gt 15 * 1024 * 1024>
					<cffile action="delete" file="#uploaded.serverDirectory#/#uploaded.serverFile#">
					<cfset response[ "errorMessage" ] = "The picture is larger than 15 MB. Please make it smaller.">
				<cfelse>
					<cfset saved = application.shop.saveProductImage(uploaded.serverDirectory & "/" & uploaded.serverFile, uploaded.clientFile, arguments.folder)>
					<cfif not saved.success and fileExists(uploaded.serverDirectory & "/" & uploaded.serverFile)>
						<cffile action="delete" file="#uploaded.serverDirectory#/#uploaded.serverFile#">
					</cfif>
					<cfset response[ "success" ] = saved.success>
					<cfset response[ "url" ] = saved.url>
					<cfset response[ "errorMessage" ] = saved.message>
				</cfif>
				<!--- The server itself refuses some files (eg. .cfm) before Shop.cfc sees them. --->
				<cfcatch type="any"><cfset response[ "errorMessage" ] = cfcatch.message contains "not accepted" ? "Please choose a picture (jpg, png, webp or gif)." : "The picture could not be saved: " & cfcatch.message></cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="uploadShopProductFile" access="remote" returnformat="json" output="false" hint="A download product's file (window 112), kept in the shop's private folder.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="productId" default="0" required="false">
		<cfargument name="file" required="false" default="">
		<cfset var response = { "success": false, "errorMessage": "", "displayName": "" }>
		<cfset var uploaded = "">
		<cfset var saved = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.productId)>
			<cftry>
				<cffile action="upload" fileField="file" destination="#getTempDirectory()#" nameConflict="makeUnique" result="uploaded">
				<cfset saved = application.shop.saveProductFile(val(arguments.productId), uploaded.serverDirectory & "/" & uploaded.serverFile, uploaded.clientFile)>
				<cfif not saved.success and fileExists(uploaded.serverDirectory & "/" & uploaded.serverFile)>
					<cffile action="delete" file="#uploaded.serverDirectory#/#uploaded.serverFile#">
				</cfif>
				<cfset response[ "success" ] = saved.success>
				<cfset response[ "displayName" ] = saved.displayName>
				<cfset response[ "errorMessage" ] = saved.message>
				<cfcatch type="any"><cfset response[ "errorMessage" ] = cfcatch.message contains "not accepted" ? "This kind of file can't be sold as a download. Zip it first." : "The file could not be saved: " & cfcatch.message></cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="markShopOrderShipped" access="remote" returnformat="json" output="false" hint="Marks a paid order as shipped (emails the buyer the first time), or back to paid.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="shopOrderId" default="0" required="false">
		<cfargument name="shipped" default="true" required="false">
		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfset var result = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.shopOrderId)>
			<cfset result = application.shop.markShipped(val(arguments.shopOrderId), isBoolean(arguments.shipped) and arguments.shipped)>
			<cfset response[ "success" ] = result.success>
			<cfset response[ "errorMessage" ] = result.message>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="refundShopOrderPayment" access="remote" returnformat="json" output="false" hint="Refunds an order through Stripe: all of it (amount 0) or up to amount.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="shopOrderId" default="0" required="false">
		<cfargument name="amount" default="0" required="false">
		<cfset var response = { "success": false, "errorMessage": "", "message": "" }>
		<cfset var result = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.shopOrderId) and isNumeric(arguments.amount) and arguments.amount gte 0>
			<cfset result = application.shop.refundOrder(val(arguments.shopOrderId), val(arguments.amount))>
			<cfset response[ "success" ] = result.success>
			<cfset response[ "message" ] = result.message>
			<cfif not result.success><cfset response[ "errorMessage" ] = len(result.message) ? result.message : "The refund couldn't be made."></cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="exportShopOrders" access="remote" returntype="void" output="true" hint="Downloads the paid orders as a CSV file (Orders window 113).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfheader statuscode="403">
			<cfcontent type="text/plain" reset="true"><cfoutput>Invalid token</cfoutput><cfabort>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif not application.Udf.isLoggedIn()>
			<cfheader statuscode="403">
			<cfcontent type="text/plain" reset="true"><cfoutput>Access denied</cfoutput><cfabort>
		</cfif>
		<cfheader name="Content-Disposition" value="attachment; filename=orders-#dateFormat(now(), 'yyyy-mm-dd')#.csv">
		<!--- The byte order mark makes Excel open the file as UTF-8. --->
		<cfcontent type="text/csv; charset=utf-8" reset="true"><cfoutput>#chr(65279)##application.shop.getOrdersCsv()#</cfoutput><cfabort>
	</cffunction>

	<!--- ********************************************************************************************************************
		The shop on the site (2026-10-21) - used by visitors, so no login and no admin CSRF token. Prices, stock and totals are
		always worked out again here from the products as they are now (Shop.cfc priceCart); the cart in the visitor's browser
		only says which products and how many. Nothing is paid or confirmed from the browser: Stripe's webhook (or the blog asking
		Stripe itself) does that. See assets/js/shop.js.
	********************************************************************************************************************* --->

	<cffunction name="getShopProducts" access="remote" returnformat="json" output="false" hint="The products for the product cards on a page: a comma-separated list of aliases, or * for every product.">
		<cfargument name="aliases" type="string" required="false" default="">
		<cfargument name="orderTokens" type="string" required="false" default="" hint="The orders this browser paid for (assets/js/shop.js keeps them), for 'You bought...'.">
		<cfset var response = { "success": true, "products": [], "currency": "" }>
		<cfset var settings = application.shop.getSettings()>
		<cfset response[ "products" ] = application.shop.getProductsForPage(left(trim(arguments.aliases), 2000))>
		<!--- The owner's labels (Shop window > Labels) and what this visitor bought before (2026-10-22). --->
		<cfset response[ "labels" ] = application.shop.getLabels()>
		<cfset response[ "bought" ] = application.shop.getBought(left(trim(arguments.orderTokens), 2000))>
		<cfset response[ "currency" ] = settings.currency>
		<cfset response[ "open" ] = settings.enabled and settings.paymentsReady>
		<!--- Why the shop shows as closed (2026-10-22), for a signed-in admin only: visitors just see "closed right now". --->
		<cfset response[ "ownerNote" ] = "">
		<cfif not response.open and application.Udf.isLoggedIn()>
			<!--- With a link that opens the admin at the right window (admin/index.cfm ?open=). --->
			<cfif not settings.paymentsReady>
				<cfset response[ "ownerNote" ] = "Only you see this: payments aren't set up yet, so visitors can't buy.">
				<cfset response[ "ownerLinkText" ] = "Add your Stripe keys in Blog Options > Payments">
				<cfset response[ "ownerLink" ] = application.baseUrl & "/admin/?open=payments">
			<cfelse>
				<cfset response[ "ownerNote" ] = "Only you see this: the shop is closed.">
				<cfset response[ "ownerLinkText" ] = "Open it in Shop > Shop is open">
				<cfset response[ "ownerLink" ] = application.baseUrl & "/admin/?open=shop">
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="priceShopCart" access="remote" returnformat="json" output="false" hint="The visitor's cart, checked and priced: lines, shipping, tax and total, and why anything changed.">
		<cfargument name="itemsJson" type="string" required="false" default="[]" hint="JSON: [{ alias, quantity }].">
		<cfset var response = { "success": false }>
		<cfset var cart = "">
		<cfset var items = isJSON(arguments.itemsJson) ? deserializeJSON(arguments.itemsJson) : []>
		<cfif isArray(items) and arrayLen(items) lte 50>
			<cfset cart = application.shop.priceCart(items)>
			<cfset response = {
				"success": true, "lines": cart.lines, "errors": cart.errors, "needsShipping": cart.needsShipping,
				"subtotalText": cart.subtotalText, "shippingText": cart.shippingText, "taxText": cart.taxText, "taxLabel": cart.taxLabel,
				"totalText": cart.totalText, "open": application.shop.getSettings().enabled and application.shop.getSettings().paymentsReady
			}>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="startShopCheckout" access="remote" returnformat="json" output="false" hint="Makes a pending order from the visitor's cart and returns Stripe's checkout address.">
		<cfargument name="itemsJson" type="string" required="false" default="[]">
		<cfargument name="returnUrl" type="string" required="false" default="" hint="The page the visitor checks out from; they come back to it from Stripe.">
		<cfset var response = { "success": false, "checkoutUrl": "", "message": "" }>
		<cfset var items = isJSON(arguments.itemsJson) ? deserializeJSON(arguments.itemsJson) : []>
		<cfset var backTo = listFirst(trim(arguments.returnUrl), "?##")>
		<cfset var ip = cgi.remote_addr>
		<cfset var key = "">
		<cfset var stamp = "">
		<cfset var recent = []>
		<cfset var started = "">
		<cfif not isArray(items) or not arrayLen(items) or arrayLen(items) gt 50>
			<cfset response[ "message" ] = "Your cart is empty.">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<!--- At most 20 checkouts an hour from one address: each makes a pending order and a Stripe checkout. --->
		<cflock name="galaxieShopCheckoutRateLimit" type="exclusive" timeout="10">
			<cfif not structKeyExists(application, "shopCheckoutRateLimit") or not isStruct(application.shopCheckoutRateLimit)>
				<cfset application.shopCheckoutRateLimit = {}>
			</cfif>
			<cfloop collection="#application.shopCheckoutRateLimit#" item="key">
				<cfset recent = []>
				<cfloop array="#application.shopCheckoutRateLimit[key]#" index="stamp">
					<cfif dateDiff("n", stamp, now()) lt 60><cfset arrayAppend(recent, stamp)></cfif>
				</cfloop>
				<cfif arrayLen(recent)><cfset application.shopCheckoutRateLimit[key] = recent><cfelse><cfset structDelete(application.shopCheckoutRateLimit, key)></cfif>
			</cfloop>
			<cfset recent = structKeyExists(application.shopCheckoutRateLimit, ip) ? application.shopCheckoutRateLimit[ip] : []>
			<cfif arrayLen(recent) gte 20>
				<cfset response[ "message" ] = "Too many checkouts have been started from your connection in the last hour. Please try again later.">
				<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
			</cfif>
			<cfif not structKeyExists(application.shopCheckoutRateLimit, ip)><cfset application.shopCheckoutRateLimit[ip] = []></cfif>
			<cfset arrayAppend(application.shopCheckoutRateLimit[ip], now())>
		</cflock>
		<!--- Back to the same page on this blog only. --->
		<cfif not len(backTo) or left(backTo, len(application.blogHostUrl)) neq application.blogHostUrl or reFind("[\s<>""']", backTo)>
			<cfset backTo = application.blogHostUrl & "/">
		</cfif>
		<cfset started = application.shop.startCheckout(items = items, returnUrl = backTo)>
		<cfset response[ "success" ] = started.success>
		<cfset response[ "checkoutUrl" ] = started.checkoutUrl>
		<cfset response[ "message" ] = started.message>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getShopCheckoutResult" access="remote" returnformat="json" output="false" hint="When a buyer comes back from Stripe: whether the order is paid, what they bought and their download links.">
		<cfargument name="sessionId" type="string" required="false" default="">
		<cfset var response = { "success": false, "paid": false }>
		<cfif reFind("^cs_[A-Za-z0-9_]+$", trim(arguments.sessionId))>
			<cfset response = application.shop.getCheckoutResult(trim(arguments.sessionId))>
		</cfif>
		<cfset response[ "labels" ] = application.shop.getLabels()>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="cancelShopCheckout" access="remote" returnformat="json" output="false" hint="The buyer came back from Stripe without paying: closes the checkout and drops the pending order.">
		<cfargument name="token" type="string" required="false" default="">
		<cfset var response = { "success": application.shop.cancelCheckout(trim(arguments.token)) }>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="saveShopPage" access="remote" returnformat="json" output="false"
			hint="Makes a page a shop page, or changes what it offers (2026-10-21, the Shop page window, 116). Returns { success, errorMessage, label }.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" required="false" default="0">
		<cfargument name="offer" type="string" required="false" default="">
		<cfset var response = { "success": false, "errorMessage": "", "label": "" }>
		<cfset var result = {}>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and isValid("integer", arguments.postId) and arguments.postId gt 0>
			<cfset result = application.shop.setPageOffer(val(arguments.postId), arguments.offer)>
			<cfset response[ "success" ] = result.success>
			<cfset response[ "errorMessage" ] = arrayToList(result.errors, " ")>
			<cfif result.success>
				<cfset response[ "label" ] = application.shop.offerLabel(application.shop.getPageOffer(val(arguments.postId)))>
				<cfset application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId))>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="removeShopPage" access="remote" returnformat="json" output="false"
			hint="Makes a shop page an ordinary page again: the products come off, the page and its text stay (2026-10-21). Returns { success }.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" required="false" default="0">
		<cfset var response = { "success": false }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and isValid("integer", arguments.postId) and arguments.postId gt 0>
			<cfset application.shop.removePage(val(arguments.postId))>
			<cfset application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId))>
			<cfset response[ "success" ] = true>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

</cfcomponent>
	
