# PhotoVerse — Product & Technical Roadmap

PhotoVerse is being developed as an all-in-one photography platform: a curated discovery gallery, creator community, and photography licensing marketplace.

## Product principles
- Preserve the dark, editorial visual identity with restrained gold accents.
- Prioritize image quality, creator credit, accessibility, responsive performance, and clear licensing.
- Never imply a sample image is for sale or that a payment has been accepted.
- Verify ownership and permissions before any image is published or listed for licensing.

## Current milestone: public-facing foundation
- Responsive gallery, category filters, search, favourites, collections and full-screen viewer.
- Marketplace preview cards and community discovery sections.
- Clear disclosure that marketplace listings are demonstrations, not purchasable inventory.

## Next milestone: real platform services
The static GitHub Pages site cannot securely provide accounts, uploads, payment processing, or shared user data by itself. These require a backend and managed services.

Recommended architecture to evaluate:
- Frontend: keep the current static site initially; consider a component-based app as the product grows.
- Authentication and database: Supabase (Postgres, Auth, Row Level Security).
- Image storage and delivery: Supabase Storage initially, with image transformations/CDN and upload limits.
- Payments: Stripe Connect or a locally appropriate payment provider after confirming supported countries, payout eligibility, tax and compliance requirements.
- Email: transactional email provider for verification, receipts and account notices.
- Monitoring: error tracking, uptime monitoring, backups and audit logs.

## Core data model
- profiles: user id, public name, biography, avatar, role, status.
- photos: creator id, title, description, category, storage key, dimensions, visibility, moderation status, rights confirmation.
- collections: owner id, title, description, visibility.
- collection_photos: collection id, photo id, sort order.
- follows: follower id, creator id.
- likes: user id, photo id.
- comments: user id, photo id, body, moderation status.
- listings: photo id, creator id, license type, price, currency, availability, status.
- orders: buyer id, listing id, amount, currency, payment provider reference, status.
- licenses: order id, buyer id, photo id, permitted usage, issue date.
- reports: reporter id, target type/id, reason, review status.

## Security and trust requirements
- Enable database row-level security on every user-owned table.
- Validate and restrict file types, file size, dimensions and upload rate; re-encode uploads and strip sensitive metadata where appropriate.
- Keep service-role keys, payment secrets and signing secrets on the server only. Never put secrets in frontend JavaScript or GitHub Pages.
- Use signed, time-limited download URLs for licensed assets.
- Add copyright/ownership declarations, takedown reporting, moderation, abuse handling and audit trails.
- Use payment-provider webhooks as the source of truth for order status; never trust a browser success redirect.
- Add privacy policy, terms, refund/licensing policy and creator agreement before launch.

## Delivery phases
1. Experience foundation — gallery, navigation, marketplace/community previews (in progress).
2. Identity — sign-up, verification, profiles, sessions and account settings.
3. Creator studio — secure uploads, metadata, drafts, publishing and portfolio management.
4. Community — follows, likes, comments, collections, reporting and moderation.
5. Marketplace — creator verification, license catalog, checkout, webhooks, receipts, payouts and download entitlements.
6. Operations — admin tools, analytics, backups, security review, accessibility and performance testing.
7. Launch — legal review, creator onboarding, support workflows and staged public release.

## Decisions required before backend implementation
- Business/legal country of operation and countries where buyers and creators will be served.
- Whether the marketplace sells digital licenses, physical prints, or both.
- Supported currencies and payout methods.
- Public launch budget and expected traffic/storage needs.
- Whether creators may publish immediately or require moderation.

## Image sourcing
The current prototype uses remote Unsplash image URLs as visual placeholders. Before commercial use, replace placeholders with creator-submitted/licensed assets or confirm the exact applicable source terms and attribution requirements. Do not list placeholder images for sale.
