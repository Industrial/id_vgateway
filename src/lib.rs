//! vgateway: the host-side LLM gateway for agent microVMs (nixos-dotfiles
//! ADR-0009 decision 7, issue #402). The guest's Claude Code talks to it with a
//! per-session bearer; vgateway checks that bearer against the slot's session
//! token file, swaps it for the host's Anthropic credential, redacts known
//! secret shapes from the request body, enforces the session's budget, streams
//! the response through unbuffered and appends one audit line per request.
//!
//! The source is Voltaic (`src/*.vlt`); `build.rs` compiles it into `OUT_DIR`
//! and these `include!`s are the only Rust in the library: `common` (the
//! error), `cli` (options), `redact`, `meter` (output tokens from a response
//! body, chunk by chunk), `session` (the token check and the budget), `audit`,
//! `proxy` (the handler and the router) and `app`.

// Lints on the *shape* of Voltaic's emitted Rust, not on decisions in the
// source (the set the nixos-dotfiles Voltaic tools share).
#![allow(
    clippy::match_like_matches_macro,
    clippy::assign_op_pattern,
    clippy::no_effect,
    clippy::unused_unit,
    clippy::collapsible_if,
    clippy::collapsible_else_if,
    clippy::manual_flatten,
    clippy::just_underscores_and_digits,
    clippy::redundant_closure,
    clippy::needless_borrow,
    clippy::needless_borrows_for_generic_args,
    clippy::field_reassign_with_default
)]

macro_rules! voltaic {
    ($name:ident) => {
        pub mod $name {
            include!(concat!(env!("OUT_DIR"), "/", stringify!($name), ".rs"));
        }
    };
}

voltaic!(common);
voltaic!(cli);
voltaic!(redact);
voltaic!(meter);
voltaic!(credential);
voltaic!(session);
voltaic!(audit);
voltaic!(proxy);
voltaic!(app);
#[cfg(test)]
voltaic!(itest);
