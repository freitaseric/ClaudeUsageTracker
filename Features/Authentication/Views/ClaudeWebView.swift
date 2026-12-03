//
//  ClaudeWebView.swift
//  ClaudeUsageTracker
//
//  Created by Eric Freitas Sampaio on 01/12/26.
//

import SwiftUI
import WebKit

struct ClaudeWebView: NSViewRepresentable {
    let session: ClaudeWebSession

    func makeNSView(context _: Context) -> NSView {
        session.webView
    }

    func updateNSView(_: NSView, context _: Context) {}
}
