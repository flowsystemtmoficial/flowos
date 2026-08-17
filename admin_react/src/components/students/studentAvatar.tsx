const AVATAR_COLORS = [
  "bg-orange-500",
  "bg-blue-500",
  "bg-purple-500",
  "bg-pink-500",
  "bg-teal-500",
  "bg-indigo-500",
  "bg-rose-500",
  "bg-cyan-500",
];

export function getStudentInitials(name: string) {
  return name
    .split(" ")
    .slice(0, 2)
    .map((n) => n[0])
    .join("")
    .toUpperCase();
}

export function getStudentAvatarColor(id: string) {
  let hash = 0;
  for (let i = 0; i < id.length; i++) {
    hash = id.charCodeAt(i) + ((hash << 5) - hash);
  }
  return AVATAR_COLORS[Math.abs(hash) % AVATAR_COLORS.length];
}

type StudentAvatarProps = {
  id: string;
  name: string;
  avatarUrl?: string;
  size?: "xs" | "sm" | "md" | "lg";
};

import { useEffect, useState } from "react";

const sizeClasses = {
  xs: "w-10 h-10 text-xs",
  sm: "w-12 h-12 text-sm",
  md: "w-20 h-20 text-2xl",
  lg: "w-32 h-32 text-4xl",
};

export function StudentAvatar({ id, name, avatarUrl, size = "md" }: StudentAvatarProps) {
  const [imageError, setImageError] = useState(false);
  const sizeClass = sizeClasses[size];
  const ringClass = size === "xs" ? "ring-2 ring-white/5" : "ring-4 ring-white/5";
  const showImage = Boolean(avatarUrl) && !imageError;

  useEffect(() => {
    setImageError(false);
  }, [avatarUrl]);

  return (
    <div
      className={`${sizeClass} rounded-full ${showImage ? "" : getStudentAvatarColor(id)} flex items-center justify-center text-white font-black shadow-xl ${ringClass} overflow-hidden shrink-0`}
    >
      {showImage ? (
        <img
          src={avatarUrl}
          alt={name}
          className="w-full h-full object-cover"
          loading="lazy"
          decoding="async"
          onError={() => setImageError(true)}
        />
      ) : (
        getStudentInitials(name)
      )}
    </div>
  );
}
