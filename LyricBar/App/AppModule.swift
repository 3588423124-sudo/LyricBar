//
//  AppModule.swift
//  LyricBar
//
//  职责：定义各功能模块统一的启动入口，方便按模块逐步接入。
//

import Foundation

/// 应用模块协议：歌单、播放、歌词、状态栏、媒体中心、设置均实现该入口。
@MainActor
protocol AppModule: AnyObject {
    /// 模块初始化入口；脚手架阶段各模块只保留空实现。
    func bootstrap()
}