export interface Subject {
  id: number;
  name: string;
  icon: string | null;
  sort_order: number;
  created_at: string | null;
}

export interface QuestionType {
  id: number;
  subject_id: number;
  name: string;
  description: string | null;
  sort_order: number;
  created_at: string | null;
  user_id?: number | null;
  is_custom?: boolean;
  question_count?: number;
}

export interface Question {
  id: number;
  subject_id: number;
  question_type_id: number;
  title: string;
  answer: string | null;
  analysis: string | null;
  difficulty: number;
  is_public: boolean;
  contributor_id: number;
  created_at: string | null;
  updated_at: string | null;
}

export interface PublicWrongBank {
  id: number;
  question_id: number;
  total_wrong_count: number;
  total_collect_count: number;
  title: string;
  answer: string | null;
  analysis: string | null;
  difficulty: number;
  subject_name: string | null;
  question_type_name: string | null;
  created_at: string | null;
}

export interface UserPrivateWrong {
  id: number;
  user_id: number;
  question_id: number;
  wrong_count: number;
  source: string;
  personal_note: string | null;
  title: string;
  answer: string | null;
  analysis: string | null;
  difficulty: number;
  subject_name: string | null;
  question_type_name: string | null;
  created_at: string | null;
}

export interface ApiResponse<T = any> {
  code: number;
  message: string;
  data: T;
}
