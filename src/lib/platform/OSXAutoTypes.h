/*
 * Deskflow -- mouse and keyboard sharing utility
 * SPDX-FileCopyrightText: (C) 2022 Synergy App Ltd
 * SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-OpenSSL-Exception
 */
#pragma once

#include <Carbon/Carbon.h>
#include <dispatch/dispatch.h>
#include <functional>
#include <memory>
#include <mutex>
#include <pthread.h>

using CFDeallocator = decltype(&CFRelease);
using AutoCFArray = std::unique_ptr<const __CFArray, CFDeallocator>;
using AutoCFDictionary = std::unique_ptr<const __CFDictionary, CFDeallocator>;
using AutoTISInputSourceRef = std::unique_ptr<__TISInputSource, CFDeallocator>;

inline std::mutex g_tisMutex;

// KeyMouse: macOS 26+ asserts that Text Input Source (TIS) calls run on the
// main dispatch queue and kills the process (SIGTRAP in
// dispatch_assert_queue) otherwise. Deskflow makes these calls from its
// event thread, so every TIS call goes through this helper, which runs the
// work on the main queue and waits for it. Running everything on the one
// main thread also serializes the calls, so no mutex is taken here (a mutex
// held across the hop could deadlock against the main thread). Do not call
// this from inside another runTisOnMainQueue block on a non-main thread.
inline void runTisOnMainQueue(const std::function<void()> &fn)
{
  if (pthread_main_np() != 0) {
    fn();
    return;
  }
  std::function<void()> copy = fn;
  dispatch_sync_f(dispatch_get_main_queue(), &copy, [](void *ctx) {
    (*static_cast<std::function<void()> *>(ctx))();
  });
}
