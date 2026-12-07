<!--- Members: sign in with another OpenID Connect service (Okta, Auth0, Keycloak...) (2026-11-14). This folder is the address registered with the service. See includes/templates/memberAccountSignIn.cfm. --->
<cfset memberProvider = "oidc">
<cfinclude template="../../includes/templates/memberAccountSignIn.cfm">
