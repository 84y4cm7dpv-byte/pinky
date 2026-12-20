import SwiftUI
import PhotosUI
import UIKit

struct ContentView: View {
    // 玻璃状态
    @State private var offset: CGSize = .zero          // 玻璃中心相对屏幕中心的偏移
    @State private var dragStart: CGSize = .zero
    @State private var retracted = false               // 是否收回成小球
    @State private var big = false                     // 双击放大
    @State private var clearGlass = false              // 透明玻璃 / 普通玻璃
    @State private var tintIndex = 0
    @State private var bgIndex = 0
    @State private var photoItem: PhotosPickerItem?
    @State private var photoImage: Image?
    @Namespace private var glassNS

    private let tints: [Color?] = [nil, .cyan, .pink, .orange, .green, .purple]
    private let tintNames = ["无色", "青", "粉", "橙", "绿", "紫"]

    private var glass: Glass {
        var g: Glass = clearGlass ? .clear : .regular
        if let t = tints[tintIndex] { g = g.tint(t) }
        return g.interactive()
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                background
                    .ignoresSafeArea()

                GlassEffectContainer(spacing: 24) {
                    if retracted {
                        handle(geo: geo)
                    } else {
                        pane(geo: geo)
                    }
                }

                controls
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .statusBarHidden(false)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let ui = UIImage(data: data) {
                    photoImage = Image(uiImage: ui)
                }
            }
        }
    }

    // MARK: - 背景：色彩丰富，衬出玻璃折射
    @ViewBuilder
    private var background: some View {
        if let photoImage {
            photoImage
                .resizable()
                .scaledToFill()
        } else {
            let palettes: [[Color]] = [
                [.indigo, .purple, .pink, .orange],
                [.teal, .cyan, .blue, .purple],
                [.orange, .red, .pink, .yellow],
                [.green, .teal, .cyan, .blue],
                [.black, .indigo, .purple, .cyan]
            ]
            let colors = palettes[bgIndex % palettes.count]
            ZStack {
                LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                // 彩色光斑，玻璃拖过去折射最明显
                Circle().fill(colors[2].opacity(0.85)).frame(width: 320, height: 320)
                    .blur(radius: 40).offset(x: -110, y: -220)
                Circle().fill(colors[3].opacity(0.85)).frame(width: 280, height: 280)
                    .blur(radius: 40).offset(x: 130, y: -60)
                Circle().fill(colors[1].opacity(0.9)).frame(width: 340, height: 340)
                    .blur(radius: 50).offset(x: -90, y: 240)
                Circle().fill(Color.white.opacity(0.55)).frame(width: 180, height: 180)
                    .blur(radius: 35).offset(x: 120, y: 300)
                // 一些文字图案，方便看玻璃的放大折射
                VStack(spacing: 26) {
                    ForEach(0..<6, id: \.self) { i in
                        Text("液态玻璃 LIQUID GLASS 液态玻璃")
                            .font(.system(size: 30, weight: .black, design: .rounded))
                            .foregroundStyle(.white.opacity(0.35))
                            .rotationEffect(.degrees(i.isMultiple(of: 2) ? -8 : 8))
                    }
                }
            }
        }
    }

    // MARK: - 可拖拽的玻璃
    private func pane(geo: GeometryProxy) -> some View {
        let w: CGFloat = big ? 320 : 240
        let h: CGFloat = big ? 240 : 170
        return VStack(spacing: 8) {
            Image(systemName: "drop.fill")
                .font(.system(size: 34))
            Text("液态玻璃")
                .font(.title2.bold())
            Text("拖我到任意地方\n双击放大 / 缩小")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .opacity(0.85)
        }
        .foregroundStyle(.primary)
        .frame(width: w, height: h)
        .glassEffect(glass, in: .rect(cornerRadius: 44))
        .glassEffectID("pane", in: glassNS)
        .offset(offset)
        .gesture(
            DragGesture()
                .onChanged { v in
                    offset = clamp(
                        CGSize(width: dragStart.width + v.translation.width,
                               height: dragStart.height + v.translation.height),
                        geo: geo, w: w, h: h)
                }
                .onEnded { v in
                    // 松手带一点惯性滑行，再弹性停住
                    let fling = CGSize(width: v.predictedEndTranslation.width - v.translation.width,
                                       height: v.predictedEndTranslation.height - v.translation.height)
                    withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) {
                        offset = clamp(
                            CGSize(width: offset.width + fling.width * 0.35,
                                   height: offset.height + fling.height * 0.35),
                            geo: geo, w: w, h: h)
                    }
                    dragStart = offset
                }
        )
        .onTapGesture(count: 2) {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.7)) { big.toggle() }
        }
        .transition(.scale(scale: 0.2).combined(with: .opacity))
    }

    // MARK: - 收回后的小球把手（贴右边缘，点一下展开）
    private func handle(geo: GeometryProxy) -> some View {
        Image(systemName: "drop.fill")
            .font(.system(size: 24))
            .frame(width: 64, height: 64)
            .glassEffect(glass, in: .circle)
            .glassEffectID("pane", in: glassNS)
            .position(x: geo.size.width - 40, y: geo.size.height * 0.45)
            .onTapGesture {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) {
                    retracted = false
                    offset = .zero
                    dragStart = .zero
                }
            }
            .transition(.scale(scale: 0.2).combined(with: .opacity))
    }

    private func clamp(_ s: CGSize, geo: GeometryProxy, w: CGFloat, h: CGFloat) -> CGSize {
        let maxX = max(0, (geo.size.width - w) / 2)
        let maxY = max(0, (geo.size.height - h) / 2)
        return CGSize(width: min(max(s.width, -maxX), maxX),
                      height: min(max(s.height, -maxY), maxY))
    }

    // MARK: - 底部玻璃控件
    private var controls: some View {
        VStack {
            Spacer()
            GlassEffectContainer(spacing: 14) {
                HStack(spacing: 14) {
                    Button {
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) {
                            retracted.toggle()
                            if !retracted { offset = .zero; dragStart = .zero }
                        }
                    } label: {
                        Label(retracted ? "展开" : "收回",
                              systemImage: retracted ? "arrow.up.left.and.arrow.down.right" : "arrow.down.right.and.arrow.up.left")
                    }
                    Button {
                        photoImage = nil
                        bgIndex += 1
                    } label: {
                        Label("换背景", systemImage: "photo.on.rectangle.angled")
                    }
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label("选照片", systemImage: "photo")
                    }
                }
                .buttonStyle(.glass)
                .font(.subheadline.bold())

                HStack(spacing: 14) {
                    Button {
                        clearGlass.toggle()
                    } label: {
                        Label(clearGlass ? "透明玻璃" : "普通玻璃", systemImage: "circle.lefthalf.filled")
                    }
                    Button {
                        tintIndex = (tintIndex + 1) % tints.count
                    } label: {
                        Label("染色：\(tintNames[tintIndex])", systemImage: "paintpalette")
                    }
                    Button {
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) {
                            offset = .zero; dragStart = .zero; retracted = false
                        }
                    } label: {
                        Label("回中间", systemImage: "scope")
                    }
                }
                .buttonStyle(.glass)
                .font(.subheadline.bold())
            }
            .padding(.bottom, 26)
            .padding(.horizontal, 12)
        }
    }
}
