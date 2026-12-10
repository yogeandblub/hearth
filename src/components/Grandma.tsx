import { useEffect, useRef, useState } from 'react'
import { useStore } from '../state/store'

/**
 * Grandma, the agent's face. She wanders the page, turns to a three-quarter view toward where
 * she's heading, blinks, and opens the chat when clicked.
 * Artwork: Layer 1 of agent-grandma.svg (Desktop/Exports), cropped to the character.
 */

const SIZE = { desktop: 96, phone: 72 }
const SPEED = 140 // px per second while walking
const reduceMotion = () => window.matchMedia('(prefers-reduced-motion: reduce)').matches
const rand = (min: number, max: number) => min + Math.random() * (max - min)

type Pose = { x: number; y: number; turn: number; walkMs: number; walking: boolean }

/** Keep her clear of the top bar, the footer bar and (on phones) the bottom tabs. */
function bounds(size: number) {
  const phone = window.innerWidth <= 720
  const top = 48 + 16
  const bottom = window.innerHeight - size - (phone ? 48 + 64 : 48) - 16
  return { minX: 16, maxX: window.innerWidth - size - 16, minY: top, maxY: Math.max(top, bottom) }
}

/** Where she sits when she isn't walking: bottom right, just above the footer. */
function home(size: number): Pose {
  const b = bounds(size)
  return { x: b.maxX, y: b.maxY, turn: 0, walkMs: 0, walking: false }
}

export function Grandma() {
  const { openChat, chatOpen } = useStore()
  const size = typeof window !== 'undefined' && window.innerWidth <= 720 ? SIZE.phone : SIZE.desktop
  const [pose, setPose] = useState<Pose>(() => home(size))
  const [blink, setBlink] = useState(false)
  const paused = useRef(false) // hovered or focused: hold still so she's easy to click
  const poseRef = useRef(pose)
  useEffect(() => { poseRef.current = pose }, [pose])

  // Wander: pick a spot, turn toward it, walk there, face front again, rest, repeat
  useEffect(() => {
    if (reduceMotion()) return
    let timer = 0
    const step = () => {
      if (paused.current || document.hidden || chatOpen) { timer = window.setTimeout(step, 1500); return }
      const b = bounds(size)
      const from = poseRef.current
      const x = rand(b.minX, b.maxX)
      const y = rand(b.minY, b.maxY)
      const dx = x - from.x
      const dist = Math.hypot(dx, y - from.y)
      const walkMs = Math.min(4500, Math.max(1200, (dist / SPEED) * 1000))
      // Three-quarter view toward the direction of travel; mostly-vertical walks barely turn
      const turn = Math.max(-1, Math.min(1, dx / 160))
      setPose({ x, y, turn, walkMs, walking: true })
      timer = window.setTimeout(() => {
        // Arrived: sometimes keep looking that way a moment before facing front
        setPose((p) => ({ ...p, walking: false, turn: Math.random() < 0.4 ? p.turn * 0.6 : 0 }))
        timer = window.setTimeout(step, rand(2500, 6000))
      }, walkMs)
    }
    timer = window.setTimeout(step, 1800)
    return () => window.clearTimeout(timer)
  }, [size, chatOpen])

  // Blink every few seconds, now and then twice in a row
  useEffect(() => {
    if (reduceMotion()) return
    let timer = 0
    const once = (then: () => void) => {
      setBlink(true)
      timer = window.setTimeout(() => { setBlink(false); then() }, 130)
    }
    const schedule = () => {
      timer = window.setTimeout(() => once(() => {
        if (Math.random() < 0.25) timer = window.setTimeout(() => once(schedule), 160)
        else schedule()
      }), rand(2200, 5500))
    }
    schedule()
    return () => window.clearTimeout(timer)
  }, [])

  // Stay on screen when the window changes size
  useEffect(() => {
    const keepInside = () => setPose((p) => {
      const b = bounds(size)
      return { ...p, x: Math.min(Math.max(p.x, b.minX), b.maxX), y: Math.min(Math.max(p.y, b.minY), b.maxY), walkMs: 0 }
    })
    window.addEventListener('resize', keepInside)
    return () => window.removeEventListener('resize', keepInside)
  }, [size])

  const t = pose.turn
  const a = Math.abs(t)
  // Fake 3D: the face slides and narrows toward the turn, features slide further (they sit in front),
  // the hat crown follows a little and the brim drifts the other way. The far eye foreshortens.
  const parts = {
    brim: `translateX(${-t * 12}px)`,
    crown: `translateX(${t * 10}px)`,
    face: `translateX(${t * 42}px) scaleX(${1 - a * 0.1})`,
    features: `translateX(${t * 38}px)`,
    leftEye: `scaleX(${t < 0 ? 1 - a * 0.35 : 1})`,
    rightEye: `scaleX(${t > 0 ? 1 - a * 0.35 : 1})`,
  }

  return (
    <button
      type="button"
      className={`grandma ${pose.walking ? 'is-walking' : ''} ${blink ? 'is-blinking' : ''} ${chatOpen ? 'is-away' : ''}`}
      style={{
        width: size,
        transform: `translate3d(${pose.x}px, ${pose.y}px, 0)`,
        transitionDuration: `${pose.walkMs}ms, 300ms`,
      }}
      onClick={() => openChat()}
      onMouseEnter={() => { paused.current = true }}
      onMouseLeave={() => { paused.current = false }}
      onFocus={() => { paused.current = true }}
      onBlur={() => { paused.current = false }}
      aria-label="Chat with Grandma"
      aria-haspopup="dialog"
      tabIndex={chatOpen ? -1 : 0}
    >
      <span className="grandma__body">
        <svg viewBox="636 165 648 700" aria-hidden="true">
          <g className="grandma__part" style={{ transform: parts.brim }}>
            <path fill="#2e3192" d="M769.106 299.743 C804.139 274.245 876.464 256.741 960 256.741 C1043.536 256.741 1115.861 274.245 1150.894 299.743 C1150.917 299.747 1150.94 299.751 1150.963 299.755 C1223.316 333.505 1273.382 406.267 1273.382 490.586 C1273.382 607.063 1177.847 701.485 1060 701.485 C1023.865 701.485 989.828 692.608 960 676.939 C930.172 692.608 896.135 701.485 860 701.485 C742.153 701.485 646.618 607.063 646.618 490.586 C646.618 406.267 696.684 333.505 769.037 299.755 C769.06 299.751 769.083 299.747 769.106 299.743 Z" />
          </g>
          <g className="grandma__part" style={{ transform: parts.crown }}>
            <path fill="#2e3192" d="M769.106 289.642 C804.139 220.529 876.464 173.085 960 173.085 C1043.536 173.085 1115.861 220.529 1150.894 289.642 C1150.917 289.653 1150.94 289.664 1150.963 289.675 C1150.94 289.671 1150.917 289.667 1150.894 289.663 C1115.861 264.164 1043.536 246.66 960 246.66 C876.464 246.66 804.139 264.164 769.106 289.663 C769.083 289.667 769.06 289.671 769.037 289.675 C769.06 289.664 769.083 289.653 769.106 289.642 Z" />
          </g>
          <g className="grandma__part" style={{ transform: parts.face }}>
            <path fill="#ed1e79" d="M752.067 582.961 C752.067 491.666 843.211 417.657 955.642 417.657 C1068.074 417.657 1159.217 491.666 1159.217 582.961 C1159.217 593.744 1157.946 604.286 1155.517 614.494 L1155.517 614.494 C1187.617 637.545 1207.856 671.237 1207.856 708.769 C1207.856 778.251 1138.489 834.577 1052.921 834.577 C1050.435 834.577 1047.963 834.529 1045.506 834.435 C1020.267 848.913 989.462 857.419 956.21 857.419 C923.067 857.419 892.354 848.969 867.161 834.577 C867.134 834.577 867.107 834.577 867.079 834.577 C781.511 834.577 712.144 778.251 712.144 708.769 C712.144 674.155 729.358 642.807 757.214 620.06 C753.846 608.134 752.067 595.716 752.067 582.961 Z" />
          </g>
          <g className="grandma__part" style={{ transform: parts.features }}>
            <g className="grandma__part" style={{ transform: parts.rightEye }}>
              <ellipse className="grandma__eye" fill="#ffffff" cx="1028.3" cy="613.683" rx="24.621" ry="52.612" />
            </g>
            <g className="grandma__part" style={{ transform: parts.leftEye }}>
              <ellipse className="grandma__eye" fill="#ffffff" cx="882.984" cy="613.683" rx="24.621" ry="52.612" />
            </g>
            <path fill="#2e3192" d="M806.371 636.906 C806.371 632.576 806.797 628.081 807.609 623.99 L830.788 623.99 C829.531 627.983 828.854 632.498 828.854 636.906 C828.854 660.155 847.701 679.002 870.95 679.002 C894.2 679.002 913.047 660.155 913.047 636.906 C913.047 632.498 912.369 627.983 911.113 623.99 L934.292 623.99 C935.104 628.081 935.53 632.576 935.53 636.906 C935.53 640.336 935.263 643.704 934.747 646.99 L977.673 646.99 C977.157 643.704 976.89 640.336 976.89 636.906 C976.89 632.576 977.316 628.081 978.128 623.99 L1001.307 623.99 C1000.051 627.983 999.373 632.498 999.373 636.906 C999.373 660.155 1018.22 679.002 1041.47 679.002 C1064.719 679.002 1083.566 660.155 1083.566 636.906 C1083.566 632.498 1082.889 627.983 1081.632 623.99 L1104.811 623.99 C1105.623 628.081 1106.049 632.576 1106.049 636.906 C1106.049 672.572 1077.136 701.485 1041.47 701.485 C1015.086 701.485 992.397 685.664 982.375 662.99 L930.045 662.99 C920.023 685.664 897.334 701.485 870.95 701.485 C835.284 701.485 806.371 672.572 806.371 636.906 Z" />
          </g>
        </svg>
      </span>
    </button>
  )
}
