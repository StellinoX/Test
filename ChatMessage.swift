import SwiftUI
import UIKit

enum ChatRole: String, Codable, CaseIterable {
    case user
    case assistant
}

struct ChatMessage: Identifiable, Codable, Equatable {
    let id: UUID
    let role: ChatRole
    var text: String
    var imageDatas: [Data] = []
    var isStreaming: Bool = false

    init(id: UUID = UUID(), role: ChatRole, text: String, isStreaming: Bool = false, imageDatas: [Data] = []) {
        self.id = id
        self.role = role
        self.text = text
        self.isStreaming = isStreaming
        self.imageDatas = imageDatas
    }

    var isUser: Bool {
        role == .user
    }
    
    #if canImport(UIKit)
    var uiImages: [UIImage] {
        imageDatas.compactMap { UIImage(data: $0) }
    }
    #endif
}

